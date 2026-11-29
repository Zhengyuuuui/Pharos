import AppKit
import Darwin
import PharosCore

/// Talks to the optional `pharos-fand` root helper. Nothing here runs as root:
/// install/uninstall go through macOS's own administrator password prompt, and
/// fan commands are single lines over the helper's 0600 Unix socket.
@MainActor
final class FanStore: ObservableObject {
    static let shared = FanStore()

    enum HelperState: Equatable {
        case notInstalled
        /// Installed but not answering (just installed, crashed, or launchd hasn't started it).
        case notResponding
        case ready
    }

    @Published private(set) var helper: HelperState = .notInstalled
    @Published private(set) var helperNeedsUpdate: Bool = false
    @Published private(set) var helperVersion: Int? = nil
    @Published private(set) var request: FanRequest = .system
    @Published private(set) var overheating = false
    @Published private(set) var unsupported = false
    @Published private(set) var busy = false
    @Published var errorMessage: String?
    /// RPM the slider is set to (kept when switching modes).
    @Published var fixedRPM: Int = UserDefaults.standard.object(forKey: "fanFixedRPM") as? Int ?? 3500 {
        didSet { UserDefaults.standard.set(fixedRPM, forKey: "fanFixedRPM") }
    }

    // MARK: - Clamshell Guard state & preferences
    @Published private(set) var clamshellEnabled: Bool = false
    @Published private(set) var sleepDisabledApplied: Bool = false
    @Published private(set) var lastClamshellAbort: ClamshellAbortReason? = nil
    @Published private(set) var clamshellRangeLastSavedAt: Date? = nil
    private var isBulkUpdatingRanges = false

    @Published var clamshellThermalMin: Int = {
        let saved = UserDefaults.standard.object(forKey: "clamshellThermalMin") as? Int ?? 78
        return Swift.min(Swift.max(saved, Int(ClamshellPolicy.minThermalAbortCelsius)), Int(ClamshellPolicy.maxThermalAbortCelsius) - 4)
    }() {
        didSet {
            guard !isBulkUpdatingRanges else { return }
            let maxAllowed = Swift.min(clamshellThermalMax - 4, Int(ClamshellPolicy.maxThermalAbortCelsius) - 4)
            let clamped = Swift.min(Swift.max(clamshellThermalMin, Int(ClamshellPolicy.minThermalAbortCelsius)), maxAllowed)
            if clamshellThermalMin != clamped { clamshellThermalMin = clamped; return }
            persistClamshellRange(clamped, key: "clamshellThermalMin")
            if clamshellThermalAbort < Double(clamped) {
                clamshellThermalAbort = Double(clamped)
            }
        }
    }

    @Published var clamshellThermalMax: Int = {
        let saved = UserDefaults.standard.object(forKey: "clamshellThermalMax") as? Int ?? 94
        return Swift.min(Swift.max(saved, Int(ClamshellPolicy.minThermalAbortCelsius) + 4), Int(ClamshellPolicy.maxThermalAbortCelsius))
    }() {
        didSet {
            guard !isBulkUpdatingRanges else { return }
            let minAllowed = Swift.max(clamshellThermalMin + 4, Int(ClamshellPolicy.minThermalAbortCelsius) + 4)
            let clamped = Swift.min(Swift.max(clamshellThermalMax, minAllowed), Int(ClamshellPolicy.maxThermalAbortCelsius))
            if clamshellThermalMax != clamped { clamshellThermalMax = clamped; return }
            persistClamshellRange(clamped, key: "clamshellThermalMax")
            if clamshellThermalAbort > Double(clamped) {
                clamshellThermalAbort = Double(clamped)
            }
        }
    }

    @Published var clamshellBatteryMin: Int = {
        let saved = UserDefaults.standard.object(forKey: "clamshellBatteryMin") as? Int ?? 10
        return Swift.min(Swift.max(saved, ClamshellPolicy.minBatteryFloorPercent), ClamshellPolicy.maxBatteryFloorPercent - 5)
    }() {
        didSet {
            guard !isBulkUpdatingRanges else { return }
            let maxAllowed = Swift.min(clamshellBatteryMax - 5, ClamshellPolicy.maxBatteryFloorPercent - 5)
            let clamped = Swift.min(Swift.max(clamshellBatteryMin, ClamshellPolicy.minBatteryFloorPercent), maxAllowed)
            if clamshellBatteryMin != clamped { clamshellBatteryMin = clamped; return }
            persistClamshellRange(clamped, key: "clamshellBatteryMin")
            if clamshellBatteryFloor < clamped {
                clamshellBatteryFloor = clamped
            }
        }
    }

    @Published var clamshellBatteryMax: Int = {
        let saved = UserDefaults.standard.object(forKey: "clamshellBatteryMax") as? Int ?? 50
        return Swift.min(Swift.max(saved, ClamshellPolicy.minBatteryFloorPercent + 5), ClamshellPolicy.maxBatteryFloorPercent)
    }() {
        didSet {
            guard !isBulkUpdatingRanges else { return }
            let minAllowed = Swift.max(clamshellBatteryMin + 5, ClamshellPolicy.minBatteryFloorPercent + 5)
            let clamped = Swift.min(Swift.max(clamshellBatteryMax, minAllowed), ClamshellPolicy.maxBatteryFloorPercent)
            if clamshellBatteryMax != clamped { clamshellBatteryMax = clamped; return }
            persistClamshellRange(clamped, key: "clamshellBatteryMax")
            if clamshellBatteryFloor > clamped {
                clamshellBatteryFloor = clamped
            }
        }
    }

    private func persistClamshellRange(_ value: Int, key: String) {
        UserDefaults.standard.set(value, forKey: key)
        UserDefaults.standard.synchronize()
        clamshellRangeLastSavedAt = Date()
    }

    @Published var clamshellThermalAbort: Double = ClamshellConfig.clampThermalAbort(
        UserDefaults.standard.object(forKey: "clamshellThermalAbort") as? Double ?? ClamshellPolicy.defaultThermalAbortCelsius
    ) {
        didSet {
            let clamped = Swift.min(Swift.max(clamshellThermalAbort, Double(clamshellThermalMin)), Double(clamshellThermalMax))
            if clamshellThermalAbort != clamped { clamshellThermalAbort = clamped; return }
            UserDefaults.standard.set(clamped, forKey: "clamshellThermalAbort")
            if clamshellEnabled { syncClamshellConfig() }
        }
    }

    @Published var clamshellBatteryFloor: Int = ClamshellConfig.clampBatteryFloor(
        UserDefaults.standard.object(forKey: "clamshellBatteryFloor") as? Int ?? ClamshellPolicy.defaultBatteryFloorPercent
    ) {
        didSet {
            let clamped = Swift.min(Swift.max(clamshellBatteryFloor, clamshellBatteryMin), clamshellBatteryMax)
            if clamshellBatteryFloor != clamped { clamshellBatteryFloor = clamped; return }
            UserDefaults.standard.set(clamped, forKey: "clamshellBatteryFloor")
            if clamshellEnabled { syncClamshellConfig() }
        }
    }

    @Published var clamshellProactiveFan: Bool = UserDefaults.standard.object(forKey: "clamshellProactiveFan") as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(clamshellProactiveFan, forKey: "clamshellProactiveFan")
            if clamshellEnabled { syncClamshellConfig() }
        }
    }

    private var currentClamshellConfig: ClamshellConfig {
        ClamshellConfig(
            enabled: clamshellEnabled,
            thermalAbortCelsius: clamshellThermalAbort,
            batteryFloorPercent: clamshellBatteryFloor,
            proactiveFanControl: clamshellProactiveFan
        )
    }

    private var heartbeat: Timer?
    private var hasViewers: Bool = false
    private var wakeObserver: NSObjectProtocol?

    func updateVisibility(hasViewers: Bool) {
        guard self.hasViewers != hasViewers else { return }
        self.hasViewers = hasViewers
        if hasViewers {
            refreshState()
        }
        scheduleTimer()
    }

    func viewAppeared() { updateVisibility(hasViewers: true) }
    func viewDisappeared() { updateVisibility(hasViewers: false) }

    private func scheduleTimer() {
        heartbeat?.invalidate()

        let interval: TimeInterval
        if request != .system || clamshellEnabled {
            // Actively controlling fans or clamshell sleep: maintain 3s heartbeat to stay ahead of 15s timeout
            interval = 3.0
        } else {
            // System mode: downclock to 30s when no windows are open, 5s when visible
            interval = hasViewers ? 5.0 : 30.0
        }

        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.beat() }
        }
        heartbeat = t
        RunLoop.main.add(t, forMode: .common)
    }

    private init() {
        // Reconcile persisted abort/floor values with saved custom min/max range bounds on startup.
        if clamshellThermalMax < clamshellThermalMin + 4 {
            clamshellThermalMax = Swift.min(clamshellThermalMin + 4, Int(ClamshellPolicy.maxThermalAbortCelsius))
        }
        if clamshellBatteryMax < clamshellBatteryMin + 5 {
            clamshellBatteryMax = Swift.min(clamshellBatteryMin + 5, ClamshellPolicy.maxBatteryFloorPercent)
        }
        let clampedThermal = Swift.min(Swift.max(clamshellThermalAbort, Double(clamshellThermalMin)), Double(clamshellThermalMax))
        if clamshellThermalAbort != clampedThermal { clamshellThermalAbort = clampedThermal }
        let clampedBattery = Swift.min(Swift.max(clamshellBatteryFloor, clamshellBatteryMin), clamshellBatteryMax)
        if clamshellBatteryFloor != clampedBattery { clamshellBatteryFloor = clampedBattery }

        refreshState()
        scheduleTimer()
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil,
                                               queue: .main) { _ in
            // Best effort; the heartbeat timeout covers crashes and force quits.
            _ = FanStore.send(.setClamshell(ClamshellConfig(enabled: false)))
            _ = FanStore.send(.set(.system))
        }

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.refreshState()
                if self.request != .system {
                    self.apply(self.request)
                }
            }
        }
    }

    deinit {
        heartbeat?.invalidate()
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }

    var isInstalled: Bool { FileManager.default.fileExists(atPath: FanHelperInstall.plistPath) }

    // MARK: - Control

    func setSystemMode() {
        apply(.system)
    }

    func resetClamshellRanges() {
        isBulkUpdatingRanges = true
        clamshellThermalMin = 78
        clamshellThermalMax = 94
        clamshellBatteryMin = 10
        clamshellBatteryMax = 50
        isBulkUpdatingRanges = false

        let d = UserDefaults.standard
        d.set(78, forKey: "clamshellThermalMin")
        d.set(94, forKey: "clamshellThermalMax")
        d.set(10, forKey: "clamshellBatteryMin")
        d.set(50, forKey: "clamshellBatteryMax")
        d.synchronize()

        clamshellThermalAbort = Swift.min(Swift.max(clamshellThermalAbort, 78.0), 94.0)
        clamshellBatteryFloor = Swift.min(Swift.max(clamshellBatteryFloor, 10), 50)
        clamshellRangeLastSavedAt = Date()
    }

    func resetSettings() {
        setClamshell(enabled: false)
        setSystemMode()
        fixedRPM = 3500
        resetClamshellRanges()
        clamshellThermalAbort = ClamshellPolicy.defaultThermalAbortCelsius
        clamshellBatteryFloor = ClamshellPolicy.defaultBatteryFloorPercent
        clamshellProactiveFan = true
    }

    func setClamshell(enabled: Bool) {
        guard helper == .ready, !helperNeedsUpdate else { return }
        busy = true
        let cfg = ClamshellConfig(
            enabled: enabled,
            thermalAbortCelsius: clamshellThermalAbort,
            batteryFloorPercent: clamshellBatteryFloor,
            proactiveFanControl: clamshellProactiveFan
        )
        if enabled { lastClamshellAbort = nil }
        Task {
            let reply = await Task.detached { FanStore.send(.setClamshell(cfg)) }.value
            busy = false
            handle(reply, failure: L10n.shared.fanCommandFailed)
            scheduleTimer()
        }
    }

    private func syncClamshellConfig() {
        guard helper == .ready, !helperNeedsUpdate else { return }
        let cfg = currentClamshellConfig
        Task {
            let reply = await Task.detached { FanStore.send(.setClamshell(cfg)) }.value
            handle(reply, failure: nil)
        }
    }

    func dismissClamshellAbort() {
        lastClamshellAbort = nil
        guard helper == .ready, !helperNeedsUpdate else { return }
        Task {
            _ = await Task.detached { FanStore.send(.clearClamshellAbort) }.value
        }
    }

    func apply(_ r: FanRequest) {
        guard helper == .ready else { return }
        busy = true
        scheduleTimer()
        Task {
            let reply = await Task.detached { FanStore.send(.set(r)) }.value
            busy = false
            handle(reply, failure: L10n.shared.fanCommandFailed)
            scheduleTimer()
        }
    }

    private func beat() {
        // Only ping while something is held; idle Pharos shouldn't touch the helper.
        let cmd: FanProtocol.Command = (request != .system || clamshellEnabled) ? .heartbeat : .status
        guard isInstalled else { if helper != .notInstalled { helper = .notInstalled }; return }
        Task {
            let reply = await Task.detached { FanStore.send(cmd) }.value
            handle(reply, failure: nil)
        }
    }

    func refreshState() {
        guard isInstalled else { helper = .notInstalled; return }
        beat()
    }

    private func handle(_ reply: FanProtocol.Reply?, failure: String?) {
        guard let reply else {
            let nextHelper: HelperState = isInstalled ? .notResponding : .notInstalled
            if helper != nextHelper { helper = nextHelper }
            if helperVersion != nil { helperVersion = nil }
            if let failure, errorMessage != failure { errorMessage = failure }
            return
        }
        if helper != .ready { helper = .ready }
        if helperVersion != reply.version { helperVersion = reply.version }
        let nextNeedsUpdate = (reply.version < FanProtocol.version)
        if helperNeedsUpdate != nextNeedsUpdate { helperNeedsUpdate = nextNeedsUpdate }

        let oldRequest = request
        let oldClamshell = clamshellEnabled
        if request != reply.request { request = reply.request }
        if overheating != reply.overheating { overheating = reply.overheating }
        if unsupported != reply.unsupported { unsupported = reply.unsupported }
        if clamshellEnabled != reply.clamshellEnabled { clamshellEnabled = reply.clamshellEnabled }
        if sleepDisabledApplied != reply.sleepDisabledApplied { sleepDisabledApplied = reply.sleepDisabledApplied }

        if let abort = reply.clamshellAbort, abort != lastClamshellAbort {
            lastClamshellAbort = abort
            Notifier.shared.notifyClamshellAbort(abort)
        }

        if oldRequest != request || oldClamshell != clamshellEnabled {
            scheduleTimer()
        }
        if !reply.ok, let failure {
            if reply.error == "bad request" && helperNeedsUpdate {
                errorMessage = L10n.shared.fanHelperNeedsUpdateError
            } else {
                errorMessage = reply.error ?? failure
            }
        }
    }

    // MARK: - Install / uninstall

    func install() {
        let l10n = L10n.shared
        guard let helperURL = Bundle.main.url(forAuxiliaryExecutable: "pharos-fand") else {
            errorMessage = l10n.fanHelperMissing
            return
        }
        let plistURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(FanHelperInstall.label).plist")
        do {
            try FanHelperInstall.plist(uid: getuid()).write(to: plistURL, atomically: true, encoding: .utf8)
        } catch {
            errorMessage = l10n.fanInstallFailed(error.localizedDescription)
            return
        }
        runAsAdmin(FanHelperInstall.installScript(helperSource: helperURL.path, plistSource: plistURL.path),
                   prompt: l10n.fanInstallPrompt) { [weak self] error in
            try? FileManager.default.removeItem(at: plistURL)
            if let error { self?.errorMessage = l10n.fanInstallFailed(error) }
            self?.waitForHelper()
        }
    }

    func uninstall() {
        let l10n = L10n.shared
        runAsAdmin(FanHelperInstall.uninstallScript, prompt: l10n.fanUninstallPrompt) { [weak self] error in
            if let error { self?.errorMessage = l10n.fanInstallFailed(error) }
            self?.request = .system
            self?.clamshellEnabled = false
            self?.sleepDisabledApplied = false
            self?.lastClamshellAbort = nil
            self?.scheduleTimer()
            self?.refreshState()
        }
    }

    private func waitForHelper() {
        Task {
            for _ in 0..<10 {
                refreshState()
                if helper == .ready { return }
                try? await Task.sleep(for: .milliseconds(500))
            }
        }
    }

    /// macOS shows its own administrator password dialog; Pharos never sees the password.
    private func runAsAdmin(_ script: String, prompt: String, done: @escaping @MainActor (String?) -> Void) {
        busy = true
        let escaped = script.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges"
        Task.detached {
            var errorInfo: NSDictionary?
            let ok = NSAppleScript(source: source)?.executeAndReturnError(&errorInfo) != nil
            let code = errorInfo?[NSAppleScript.errorNumber] as? Int
            // -128 = user cancelled the password prompt; not an error worth showing.
            let message: String? = ok || code == -128 ? nil : (errorInfo?[NSAppleScript.errorMessage] as? String ?? "error \(code ?? 0)")
            await MainActor.run {
                self.busy = false
                done(message)
            }
        }
    }

    // MARK: - Socket

    /// One request, one reply. Blocking; call off the main thread.
    nonisolated static func send(_ command: FanProtocol.Command) -> FanProtocol.Reply? {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var on: Int32 = 1
        setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let path = Array(FanProtocol.socketPath.utf8)
        withUnsafeMutableBytes(of: &addr.sun_path) { buf in
            for (i, b) in path.prefix(buf.count - 1).enumerated() { buf[i] = b }
        }
        let connected = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard connected == 0 else { return nil }
        let line = Array((FanProtocol.encode(command) + "\n").utf8)
        guard line.withUnsafeBytes({ write(fd, $0.baseAddress, $0.count) }) == line.count else { return nil }
        var buf = [UInt8](repeating: 0, count: 1024)
        let n = buf.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
        guard n > 0 else { return nil }
        return try? JSONDecoder().decode(FanProtocol.Reply.self, from: Data(buf.prefix(n)))
    }
}
