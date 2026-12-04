import AppKit
import PharosCore

/// Scans processes, ports and machine memory. Polls at `refreshSeconds` while a
/// popover / main window is visible, otherwise every `backgroundSeconds` so the
/// memory-history charts have data when opened.
@MainActor
final class ProjectStore: ObservableObject {
    /// Everything one scan produces, published as a single value: each separate
    /// @Published write re-renders every observing view (and its GPU layers).
    struct ScanState {
        var projects: [Project] = []
        var chrome: [ChromeInstance] = []
        /// Every TCP port any of the user's processes listens on (for launch conflict checks).
        var listeningPorts: Set<UInt16> = []
        var apps: [AppUsage] = []
        var system: SystemMemoryStats?
        var volumes: [DiskVolume] = []
        var thermals: ThermalSnapshot?
        var thermalState: ProcessInfo.ThermalState = .nominal
        var thermalDiagnosis: ThermalDiagnosisReport?
        var cpuDiagnosis: CPUDiagnosisReport?
        var lastScan: Date?
        var memoryDiagnosis: MemoryDiagnosisReport = MemoryDiagnosisReport(items: [], reclaimableBytes: 0)
    }

    @Published private(set) var state = ScanState()
    /// Not @Published: only the refresh spinner needs it (see `ScanActivity`).
    let activity = ScanActivity()

    var projects: [Project] { state.projects }
    var chrome: [ChromeInstance] { state.chrome }
    var apps: [AppUsage] { state.apps }
    var system: SystemMemoryStats? { state.system }
    var volumes: [DiskVolume] { state.volumes }
    var thermals: ThermalSnapshot? { state.thermals }
    var thermalState: ProcessInfo.ThermalState { state.thermalState }
    var thermalDiagnosis: ThermalDiagnosisReport? { state.thermalDiagnosis }
    var cpuDiagnosis: CPUDiagnosisReport? { state.cpuDiagnosis }
    var memoryDiagnosis: MemoryDiagnosisReport { state.memoryDiagnosis }
    private var internalHistory = MemoryHistory(window: 3600, minInterval: 10)
    var history: MemoryHistory { internalHistory }
    var lastScan: Date? { state.lastScan }
    var isScanning: Bool { activity.isScanning }
    var hasViewers: Bool { viewers > 0 }
    private var lastProcesses: [ProcessSnapshot] = []
    private var lastProcessScanDate: Date = .distantPast
    private var watchdog = ProcessWatchdog()
    /// Projects that survived SIGTERM; UI offers a force kill for these.
    @Published private(set) var stubborn: Set<String> = []
    /// Projects with a signal in flight; rows show "Stopping…" until the processes are gone.
    @Published private(set) var stopping: Set<String> = []
    /// Culprit processes currently being terminated.
    @Published private(set) var terminatingPIDs: Set<Int32> = []
    /// A refresh requested while a scan was running; replayed as soon as that scan ends
    /// so a stop / quit is never left waiting for the next timer tick.
    private var refreshQueued = false

    // MARK: - Disabled Services Cache
    private var cachedDisabledServices: Set<String> = []
    private var lastDisabledServicesQuery: Date = .distantPast
    private let disabledServicesCacheTTL: TimeInterval = 60

    func invalidateDisabledServicesCache() {
        lastDisabledServicesQuery = .distantPast
    }

    @Published var refreshSeconds: Int {
        didSet {
            UserDefaults.standard.set(refreshSeconds, forKey: Keys.refresh)
            scheduleTimer()
        }
    }
    @Published var showSystem: Bool {
        didSet {
            UserDefaults.standard.set(showSystem, forKey: Keys.showSystem)
            Task { await refresh() }
        }
    }

    private enum Keys {
        static let refresh = "refreshSeconds"
        static let showSystem = "showSystemProcesses"
    }

    func resetSettings() {
        refreshSeconds = 5
        showSystem = false
    }

    private let backgroundSeconds: TimeInterval = 30
    private var timer: Timer?
    private var viewers = 0
    private var scansSinceRelief = 0
    private var hasRelievedStartupHeap = false
    private var mountObservers: [NSObjectProtocol] = []

    init() {
        let saved = UserDefaults.standard.integer(forKey: Keys.refresh)
        refreshSeconds = saved > 0 ? saved : 5
        showSystem = UserDefaults.standard.bool(forKey: Keys.showSystem)
        scheduleTimer()
        // A drive plugged in or ejected shows up right away, not at the next poll.
        let center = NSWorkspace.shared.notificationCenter
        mountObservers = [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification,
                          NSWorkspace.didRenameVolumeNotification].map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in await self?.refreshVolumes() }
            }
        }
        Task { await refresh() }
    }

    deinit {
        timer?.invalidate()
        let center = NSWorkspace.shared.notificationCenter
        mountObservers.forEach(center.removeObserver)
    }

    var totalMemory: UInt64 { projects.reduce(0) { $0 + $1.memoryBytes } }
    var totalPorts: Int { projects.reduce(0) { $0 + $1.ports.count } }
    var exposedPorts: Int { projects.reduce(0) { $0 + $1.ports.filter { !$0.loopbackOnly }.count } }
    /// Sum of footprints of the current user's processes.
    var userAppsMemory: UInt64 { apps.reduce(0) { $0 + $1.memoryBytes } }

    func project(id: String) -> Project? { projects.first { $0.id == id } }

    // MARK: - Visibility-driven polling

    func viewAppeared() {
        viewers += 1
        if viewers == 1 {
            Task { await refresh() }
            scheduleTimer()
            BatteryStore.shared.updateVisibility(hasViewers: true)
            FanStore.shared.updateVisibility(hasViewers: true)
        }
    }

    func viewDisappeared() {
        viewers = max(0, viewers - 1)
        if viewers == 0 {
            scheduleTimer()
            BatteryStore.shared.updateVisibility(hasViewers: false)
            FanStore.shared.updateVisibility(hasViewers: false)
            lastProcesses = []
            malloc_zone_pressure_relief(nil, 0)
        }
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let interval: TimeInterval
        if viewers > 0 {
            interval = TimeInterval(refreshSeconds)
        } else if Notifier.shared.watchdog.autoKillEnabled
                    || (state.system?.usedFraction ?? 0) >= 0.75
                    || (state.system?.pressure ?? .normal) != .normal {
            interval = 10
        } else {
            interval = backgroundSeconds
        }
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
    }

    func refreshWatchdogSchedule() {
        scheduleTimer()
    }

    func refresh() async {
        if DemoMode.isEnabled { return }
        guard !activity.isScanning else {
            refreshQueued = true
            return
        }
        activity.isScanning = true
        defer {
            activity.isScanning = false
            if refreshQueued {
                refreshQueued = false
                Task { [weak self] in await self?.refresh() }
            }
        }
        // Not awaited: a slow or disconnected network share must not delay ports/memory.
        Task { await refreshVolumes() }
        Task { await refreshThermals() }
        let include = showSystem
        let shouldQueryDisabled = Date().timeIntervalSince(lastDisabledServicesQuery) >= disabledServicesCacheTTL
        let currentCachedDisabled = cachedDisabledServices
        let (projects, chrome, ports, apps, system, diagnosis, all, newDisabledServices, scanDate) = await Task.detached(priority: .utility) {
            autoreleasepool {
                let all = ProcessScanner.scan()
                let scanDate = Date()
                let chrome = ChromeInstances.find(in: all)
                // Chrome instances get their own page; keep debug-port browsers out
                // of the project list even when "show background apps" is on.
                let chromePIDs = Set(chrome.flatMap(\.allPIDs))
                let disabledServices = shouldQueryDisabled
                    ? MemoryDoctor.queryDisabledServices()
                    : currentCachedDisabled
                var disabledDaemons: Set<KnownBloatedDaemon> = []
                for d in KnownBloatedDaemon.allCases where d.supportsLaunchdToggle {
                    if d.launchdServiceNames.allSatisfy({ disabledServices.contains($0) }) {
                        disabledDaemons.insert(d)
                    }
                }
                let diagnosis = MemoryDoctor.diagnose(processes: all, disabledDaemons: disabledDaemons)
                return (ProjectGrouper.group(all.filter { !chromePIDs.contains($0.pid) }, includeSystem: include),
                        chrome,
                        Set(all.flatMap { $0.ports.map(\.port) }),
                        AppGrouper.group(all),
                        SystemMemory.read(),
                        diagnosis,
                        all,
                        shouldQueryDisabled ? disabledServices : nil,
                        scanDate)
            }
        }.value
        if let newDisabled = newDisabledServices {
            cachedDisabledServices = newDisabled
            lastDisabledServicesQuery = Date()
        }
        // Only retain the full process snapshot list while UI windows/popovers are open.
        lastProcesses = viewers > 0 ? all : []
        lastProcessScanDate = scanDate
        let thermalDiag = ThermalDoctor.diagnose(
            thermals: state.thermals,
            thermalState: state.thermalState,
            processes: all,
            battery: BatteryStore.shared.reading
        )
        let wdConfig = Notifier.shared.watchdog
        let diagMemThresholdBytes = UInt64(min(8, wdConfig.alertMemoryGB)) * 1024 * 1024 * 1024
        let cpuDiag = CPUDoctor.diagnose(
            processes: all,
            chipTemperature: state.thermals?.peakChipTemperature,
            memoryThresholdBytes: diagMemThresholdBytes,
            now: scanDate
        )
        evaluateWatchdog(all: all, config: wdConfig, now: scanDate)
        let now = Date()
        internalHistory.append(MemorySample(
            date: now,
            systemUsed: system?.used ?? 0,
            projects: projects.map { ProjectSample(id: $0.id, name: $0.name, bytes: $0.memoryBytes) }
        ))

        let oldFraction = state.system?.usedFraction ?? 0
        let newFraction = system?.usedFraction ?? oldFraction
        let fractionDiff = abs(newFraction - oldFraction)
        let memoryUnchanged = fractionDiff < 0.01

        let projectsUnchanged = (projects == state.projects)
        let portsUnchanged = (ports == state.listeningPorts)

        if viewers == 0 && projectsUnchanged && portsUnchanged && memoryUnchanged && state.memoryDiagnosis == diagnosis && state.thermalDiagnosis == thermalDiag && state.cpuDiagnosis == cpuDiag {
            // In low-frequency background mode, periodically relieve malloc pressure so
            // dirty reclaimable pages don't unnecessarily bloat the app's idle footprint.
            malloc_zone_pressure_relief(nil, 0)
            return
        }

        var next = state
        next.projects = projects
        next.chrome = chrome
        next.listeningPorts = ports
        next.apps = apps
        if let system { next.system = system }
        next.lastScan = now
        next.memoryDiagnosis = diagnosis
        next.thermalDiagnosis = thermalDiag
        next.cpuDiagnosis = cpuDiag
        state = next
        let alive = stubborn.intersection(projects.map(\.id))
        if alive != stubborn { stubborn = alive }
        ChromeStore.shared.clearStubborn(keeping: Set(chrome.map(\.id)))
        scansSinceRelief += 1
        if viewers == 0 || !hasRelievedStartupHeap || scansSinceRelief >= 4 {
            hasRelievedStartupHeap = true
            scansSinceRelief = 0
            malloc_zone_pressure_relief(nil, 0)
        }
        if viewers == 0 {
            scheduleTimer()
        }
    }

    private func evaluateWatchdog(all: [ProcessSnapshot], config: WatchdogRuleConfig, now: Date) {
        var cpuMap: [Int32: Double] = [:]
        cpuMap.reserveCapacity(all.count)
        for p in all {
            if let pct = p.cpuPercent ?? CPURateTracker.shared.cachedCpuPercent(for: p.pid) {
                cpuMap[p.pid] = pct
            }
        }
        let favDirs = Set(WorkspaceStore.shared.favorites.map(\.directory))
        let result = watchdog.evaluate(
            processes: all,
            cpuPercentByPID: cpuMap,
            config: config,
            chipTemperature: state.thermals?.peakChipTemperature,
            now: now,
            favoriteDirectories: favDirs,
            terminatingPIDs: terminatingPIDs
        )
        for alert in result.alerts {
            Notifier.shared.notifyProcessOverload(alert)
        }
        for target in result.killTargets {
            autoTerminateCulprit(target)
        }
    }

    private func autoTerminateCulprit(_ target: WatchdogKillTarget) {
        let me = getpid()
        guard target.pid > 1 && target.pid != me && !terminatingPIDs.contains(target.pid) else { return }
        terminatingPIDs.insert(target.pid)
        ProcessControl.send(.terminate, to: [target.pid])
        Task { [weak self] in
            let exited = await ProcessControl.waitForExit([target.pid], timeout: 3.0)
            if !exited {
                ProcessControl.send(.kill, to: [target.pid])
                _ = await ProcessControl.waitForExit([target.pid], timeout: 1.0)
            }
            guard let self else { return }
            self.terminatingPIDs.remove(target.pid)
            Notifier.shared.recordAutoKill(AutoKillAuditEntry(
                pid: target.pid,
                name: target.name,
                cpuPercent: target.cpuPercent,
                memoryBytes: target.memoryBytes,
                reason: target.reason,
                fullCommand: target.fullCommand,
                workingDirectory: target.workingDirectory,
                forceKilled: !exited
            ))
            await self.refresh()
        }
    }

    func applyMockState(_ mock: ScanState) {
        self.state = mock
    }

    func seedHistoryForCapture(_ samples: [MemorySample]) {
        var h = MemoryHistory(window: 3600, minInterval: 10)
        for s in samples.sorted(by: { $0.date < $1.date }) {
            h.append(s)
        }
        internalHistory = h
    }

    func reclaimBloatedDaemon(_ daemon: KnownBloatedDaemon) async {
        guard let item = state.memoryDiagnosis.items.first(where: { $0.daemon == daemon }) else { return }
        await MemoryDoctor.reclaim(pids: item.pids)
        await refresh()
    }

    func reclaimAllBloatedDaemons() async {
        await MemoryDoctor.reclaimAllBloated(in: state.memoryDiagnosis)
        await refresh()
    }

    func toggleDaemonAutostart(_ daemon: KnownBloatedDaemon) async {
        guard daemon.supportsLaunchdToggle else { return }
        let item = state.memoryDiagnosis.items.first(where: { $0.daemon == daemon })
        let currentDisabled = item?.isLaunchdDisabled ?? false
        if currentDisabled {
            await Task.detached(priority: .userInitiated) {
                MemoryDoctor.setDaemonDisabled(false, daemon: daemon)
            }.value
        } else {
            await MemoryDoctor.disableAndStop(daemon: daemon, pids: item?.pids ?? [])
        }
        invalidateDisabledServicesCache()
        await refresh()
    }

    func disableAllRecommendedDaemons() async {
        await MemoryDoctor.disableAllRecommended(in: state.memoryDiagnosis)
        invalidateDisabledServicesCache()
        await refresh()
    }

    /// At most one read in flight: if a share hangs, later polls skip instead of piling up threads.
    private var readingVolumes = false

    private func refreshVolumes() async {
        guard !readingVolumes else { return }
        readingVolumes = true
        defer { readingVolumes = false }
        let volumes = await Task.detached(priority: .utility) { DiskVolumes.read() }.value
        if volumes != state.volumes { state.volumes = volumes }
    }

    private var readingThermals = false

    /// Separate task like volumes: SMC reads are fast (~50 ms) but the first one
    /// enumerates every key (~300 ms) and must not hold up the process scan.
    func refreshThermals() async {
        if DemoMode.isEnabled { return }
        guard !readingThermals else { return }
        readingThermals = true
        defer { readingThermals = false }
        guard let snap = (await Task.detached(priority: .utility) { Thermals.read() }.value) else { return }
        let level = ProcessInfo.processInfo.thermalState
        if snap != state.thermals || level != state.thermalState || state.thermalDiagnosis == nil || state.cpuDiagnosis == nil {
            var next = state
            next.thermals = snap
            next.thermalState = level
            if !lastProcesses.isEmpty {
                next.thermalDiagnosis = ThermalDoctor.diagnose(
                    thermals: snap,
                    thermalState: level,
                    processes: lastProcesses,
                    battery: BatteryStore.shared.reading
                )
                // Pass `lastProcessScanDate` so thermal-only refreshes re-evaluate chip
                // temperature thresholds without decaying or pruning `CPURateTracker`.
                let wdConfig = Notifier.shared.watchdog
                let diagMemThresholdBytes = UInt64(min(8, wdConfig.alertMemoryGB)) * 1024 * 1024 * 1024
                next.cpuDiagnosis = CPUDoctor.diagnose(
                    processes: lastProcesses,
                    chipTemperature: snap.peakChipTemperature,
                    memoryThresholdBytes: diagMemThresholdBytes,
                    now: lastProcessScanDate
                )
            }
            state = next
        }
    }

    func revealVolume(_ v: DiskVolume) {
        NSWorkspace.shared.open(URL(fileURLWithPath: v.path, isDirectory: true))
    }

    // MARK: - Actions

    /// Terminate process(es) listening on a specific port.
    func terminatePort(_ port: ListeningPort, graceSeconds: Double = 3) {
        if DemoMode.isEnabled {
            for project in state.projects where project.ports.contains(where: { $0.port == port.port }) {
                DemoMode.simulateStop(project: project, in: self)
            }
            return
        }
        let me = getpid()
        var targetPIDs: [Int32] = []
        var affectedProjects: [Project] = []
        for project in state.projects {
            if project.ports.contains(where: { $0.port == port.port }) {
                affectedProjects.append(project)
                for l in project.listeners where l.ports.contains(where: { $0.port == port.port }) {
                    targetPIDs.append(l.pid)
                }
            }
        }
        for p in affectedProjects {
            recentlyStopped[p.directory ?? p.id] = Date()
            stopping.insert(p.id)
        }
        Task { [weak self] in
            var pids = targetPIDs.filter { $0 > 1 && $0 != me }
            if pids.isEmpty {
                let all = await Task.detached(priority: .userInitiated) { ProcessScanner.scan() }.value
                pids = all.filter { $0.ports.contains(where: { $0.port == port.port }) }.map(\.pid).filter { $0 > 1 && $0 != me }
            }
            guard !pids.isEmpty else {
                await self?.refresh()
                return
            }
            ProcessControl.send(.terminate, to: pids)
            let exited = await ProcessControl.waitForExit(pids, timeout: graceSeconds)
            guard let self else { return }
            if !exited {
                ProcessControl.send(.kill, to: pids)
                _ = await ProcessControl.waitForExit(pids, timeout: 1.0)
            }
            for p in affectedProjects {
                self.removeLocally(p.id)
                self.stopping.remove(p.id)
            }
            await self.refresh()
        }
    }

    /// Terminate a culprit process diagnosed as causing high heat or CPU load.
    func terminateCulprit(pid: Int32) {
        let me = getpid()
        guard pid > 1 && pid != me else { return }
        terminatingPIDs.insert(pid)
        ProcessControl.send(.terminate, to: [pid])
        Task { [weak self] in
            let exited = await ProcessControl.waitForExit([pid], timeout: 3.0)
            if !exited {
                ProcessControl.send(.kill, to: [pid])
                _ = await ProcessControl.waitForExit([pid], timeout: 1.0)
            }
            guard let self else { return }
            self.terminatingPIDs.remove(pid)
            await self.refresh()
        }
    }

    /// SIGTERM, then poll every 100 ms: the row disappears as soon as the processes exit
    /// instead of after a fixed delay. Still alive after `graceSeconds` → offer force kill.
    func terminate(_ project: Project, graceSeconds: Double = 3) {
        if DemoMode.isEnabled {
            DemoMode.simulateStop(project: project, in: self)
            return
        }
        recentlyStopped[project.directory ?? project.id] = Date()
        let pids = killablePIDs(project)
        stopping.insert(project.id)
        ProcessControl.send(.terminate, to: pids)
        Task { [weak self] in
            let exited = await ProcessControl.waitForExit(pids, timeout: graceSeconds)
            guard let self else { return }
            if exited {
                self.removeLocally(project.id)
            } else {
                self.stubborn.insert(project.id)
            }
            self.stopping.remove(project.id)
            await self.refresh()
        }
    }

    func forceKill(_ project: Project) {
        if DemoMode.isEnabled {
            DemoMode.simulateStop(project: project, in: self)
            return
        }
        recentlyStopped[project.directory ?? project.id] = Date()
        let pids = killablePIDs(project)
        stopping.insert(project.id)
        stubborn.remove(project.id)
        ProcessControl.send(.kill, to: pids)
        Task { [weak self] in
            _ = await ProcessControl.waitForExit(pids, timeout: 1.5)
            guard let self else { return }
            self.removeLocally(project.id)
            self.stopping.remove(project.id)
            await self.refresh()
        }
    }

    /// Drop a stopped project right away; the following scan confirms it.
    private func removeLocally(_ id: String) {
        guard state.projects.contains(where: { $0.id == id }) else { return }
        var next = state
        next.projects.removeAll { $0.id == id }
        state = next
    }

    /// Same for a quit browser instance.
    func removeChromeLocally(_ id: String) {
        guard state.chrome.contains(where: { $0.id == id }) else { return }
        var next = state
        next.chrome.removeAll { $0.id == id }
        state = next
    }

    /// Project folders stopped from Pharos, so the "stopped unexpectedly"
    /// notification skips them. Entries expire after a minute.
    private var recentlyStopped: [String: Date] = [:]

    func stoppedByUser(within seconds: TimeInterval = 60) -> Set<String> {
        let cutoff = Date().addingTimeInterval(-seconds)
        recentlyStopped = recentlyStopped.filter { $0.value > cutoff }
        return Set(recentlyStopped.keys)
    }

    private func killablePIDs(_ project: Project) -> [Int32] {
        let me = getpid()
        return project.allPIDs.filter { $0 != me }
    }

    func openInBrowser(_ port: ListeningPort) {
        guard let url = URL(string: "http://localhost:\(port.port)") else { return }
        NSWorkspace.shared.open(url)
    }

    func revealInFinder(_ project: Project) {
        guard let dir = project.directory else { return }
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dir)
    }
}

/// Separate tiny observable so the spinner can update without re-rendering charts.
@MainActor
final class ScanActivity: ObservableObject {
    @Published var isScanning = false
}
