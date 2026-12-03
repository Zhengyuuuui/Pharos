import Combine
import Foundation
import PharosCore
import UserNotifications

enum ActiveAlertLevel: String, Sendable, Equatable {
    case info
    case warning
    case critical
}

/// Represents an active, unresolved real-time system issue shown as an in-app banner.
struct ActiveAlertBanner: Identifiable, Equatable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let level: ActiveAlertLevel
    let targetItem: MainWindowView.SidebarItem

    init(
        id: String,
        icon: String,
        title: String,
        subtitle: String,
        level: ActiveAlertLevel = .warning,
        targetItem: MainWindowView.SidebarItem
    ) {
        self.id = id
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
        self.level = level
        self.targetItem = targetItem
    }
}

/// Intelligent local notifications and active in-app alerts (no network/tracking).
/// Conforms to UNUserNotificationCenterDelegate for immediate foreground banners, sound, and deep-link click navigation.
@MainActor
final class Notifier: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    static let shared = Notifier()

    @Published var memory: Bool { didSet { save(memory, Keys.memory); requestIfNeeded() } }
    @Published var disk: Bool { didSet { save(disk, Keys.disk); requestIfNeeded() } }
    @Published var favoriteExit: Bool { didSet { save(favoriteExit, Keys.favoriteExit); requestIfNeeded() } }
    @Published var thermal: Bool { didSet { save(thermal, Keys.thermal); requestIfNeeded() } }
    @Published var bloat: Bool { didSet { save(bloat, Keys.bloat); requestIfNeeded() } }
    @Published var appUpdate: Bool { didSet { save(appUpdate, Keys.appUpdate); requestIfNeeded() } }
    @Published var memoryThreshold: Double {
        didSet {
            let clamped = AlertState.clampMemoryThreshold(memoryThreshold)
            if memoryThreshold != clamped { memoryThreshold = clamped; return }
            saveDouble(clamped, Keys.memoryThreshold)
            evaluate()
        }
    }
    @Published var thermalThreshold: Double {
        didSet {
            let clamped = AlertState.clampThermalThreshold(thermalThreshold)
            if thermalThreshold != clamped { thermalThreshold = clamped; return }
            saveDouble(clamped, Keys.thermalThreshold)
            evaluate()
        }
    }
    @Published var bloatThresholdMB: Int {
        didSet {
            let clamped = AlertState.clampBloatThresholdMB(bloatThresholdMB)
            if bloatThresholdMB != clamped { bloatThresholdMB = clamped; return }
            UserDefaults.standard.set(clamped, forKey: Keys.bloatThresholdMB)
            evaluate()
        }
    }
    @Published var diskThreshold: Double {
        didSet {
            let clamped = AlertState.clampDiskThreshold(diskThreshold)
            if diskThreshold != clamped { diskThreshold = clamped; return }
            saveDouble(clamped, Keys.diskThreshold)
            evaluate()
        }
    }
    @Published var watchdog: WatchdogRuleConfig {
        didSet { saveWatchdogConfig() }
    }
    @Published private(set) var autoKillAuditLog: [AutoKillAuditEntry] = []

    var memoryThresholdPercent: Int {
        get { Int((memoryThreshold * 100).rounded()) }
        set { memoryThreshold = AlertState.clampMemoryThreshold(Double(newValue) / 100.0) }
    }

    var thermalThresholdCelsius: Int {
        get { Int(thermalThreshold.rounded()) }
        set { thermalThreshold = AlertState.clampThermalThreshold(Double(newValue)) }
    }

    var diskThresholdPercent: Int {
        get { Int((diskThreshold * 100).rounded()) }
        set { diskThreshold = AlertState.clampDiskThreshold(Double(newValue) / 100.0) }
    }

    /// Set when macOS has notifications turned off for Pharos in System Settings.
    @Published private(set) var denied = false

    /// Real-time unresolved alerts for in-app alert strip display.
    @Published private(set) var activeInAppAlerts: [ActiveAlertBanner] = []

    /// Persistent timeline of recent notifications for the in-app Notification Center.
    @Published private(set) var history: NotificationHistory = NotificationHistory()

    /// Feedback pulse when test notification is triggered.
    @Published private(set) var testNotificationDelivered = false

    /// Transient in-app toast banner for live preview/test feedback (auto-dismisses after 4.2s).
    @Published private(set) var demoToastBanner: ActiveAlertBanner? = nil

    private var demoToastTask: Task<Void, Never>?

    private enum Keys {
        static let memory = "notifyMemory"
        static let disk = "notifyDisk"
        static let favoriteExit = "notifyFavoriteExit"
        static let thermal = "notifyThermal"
        static let bloat = "notifyBloat"
        static let appUpdate = "notifyAppUpdate"
        static let memoryThreshold = "notifyMemoryThreshold"
        static let thermalThreshold = "notifyThermalThreshold"
        static let bloatThresholdMB = "notifyBloatThresholdMB"
        static let diskThreshold = "notifyDiskThreshold"
        static let migratedV2 = "pharos.notificationsMigratedV2"
        static let history = "pharos.notificationHistoryV1"
        static let watchdog = "pharos.watchdogConfigV1"
        static let watchdogAudit = "pharos.watchdogAuditLogV1"
    }

    private var state = AlertState()
    private var dismissedInAppAlertIDs: Set<String> = []
    private var cancellable: AnyCancellable?
    private weak var store: ProjectStore?

    private override init() {
        let d = UserDefaults.standard
        let isMigrated = d.bool(forKey: Keys.migratedV2)

        let initialMemory: Bool
        let initialDisk: Bool
        let initialFavoriteExit: Bool
        let initialThermal: Bool
        let initialBloat: Bool
        let initialAppUpdate: Bool
        let initialMemoryThreshold: Double
        let initialThermalThreshold: Double
        let initialBloatThresholdMB: Int
        let initialDiskThreshold: Double

        if !isMigrated {
            // Fresh install or v3.2.0 upgrade: enable core guard notifications by default
            initialMemory = true
            initialDisk = true
            initialFavoriteExit = true
            initialThermal = true
            initialBloat = true
            initialAppUpdate = true
            initialMemoryThreshold = AlertState.memoryUsedFraction
            initialThermalThreshold = AlertState.thermalTriggerCelsius
            initialBloatThresholdMB = 500
            initialDiskThreshold = 0.90
        } else {
            initialMemory = d.object(forKey: Keys.memory) as? Bool ?? true
            initialDisk = d.object(forKey: Keys.disk) as? Bool ?? true
            initialFavoriteExit = d.object(forKey: Keys.favoriteExit) as? Bool ?? true
            initialThermal = d.object(forKey: Keys.thermal) as? Bool ?? true
            initialBloat = d.object(forKey: Keys.bloat) as? Bool ?? true
            initialAppUpdate = d.object(forKey: Keys.appUpdate) as? Bool ?? true
            let savedMemory = d.object(forKey: Keys.memoryThreshold) as? Double
            initialMemoryThreshold = AlertState.clampMemoryThreshold(savedMemory ?? AlertState.memoryUsedFraction)
            let savedThermal = d.object(forKey: Keys.thermalThreshold) as? Double
            initialThermalThreshold = AlertState.clampThermalThreshold(savedThermal ?? AlertState.thermalTriggerCelsius)
            let savedBloat = d.object(forKey: Keys.bloatThresholdMB) as? Int
            initialBloatThresholdMB = AlertState.clampBloatThresholdMB(savedBloat ?? 500)
            let savedThreshold = d.double(forKey: Keys.diskThreshold)
            initialDiskThreshold = savedThreshold > 0.50 ? AlertState.clampDiskThreshold(savedThreshold) : 0.90
        }

        memory = initialMemory
        disk = initialDisk
        favoriteExit = initialFavoriteExit
        thermal = initialThermal
        bloat = initialBloat
        appUpdate = initialAppUpdate
        memoryThreshold = initialMemoryThreshold
        thermalThreshold = initialThermalThreshold
        bloatThresholdMB = initialBloatThresholdMB
        diskThreshold = initialDiskThreshold

        if let wData = d.data(forKey: Keys.watchdog),
           let decodedWatchdog = try? JSONDecoder().decode(WatchdogRuleConfig.self, from: wData) {
            watchdog = decodedWatchdog
        } else {
            watchdog = WatchdogRuleConfig()
        }

        super.init()

        if let data = d.data(forKey: Keys.history),
           let decoded = try? JSONDecoder().decode(NotificationHistory.self, from: data) {
            history = decoded
        }
        if let aData = d.data(forKey: Keys.watchdogAudit),
           let decodedAudit = try? JSONDecoder().decode([AutoKillAuditEntry].self, from: aData) {
            autoKillAuditLog = Array(decodedAudit.prefix(30))
        }

        if !isMigrated {
            d.set(initialMemory, forKey: Keys.memory)
            d.set(initialDisk, forKey: Keys.disk)
            d.set(initialFavoriteExit, forKey: Keys.favoriteExit)
            d.set(initialThermal, forKey: Keys.thermal)
            d.set(initialBloat, forKey: Keys.bloat)
            d.set(initialAppUpdate, forKey: Keys.appUpdate)
            d.set(initialMemoryThreshold, forKey: Keys.memoryThreshold)
            d.set(initialThermalThreshold, forKey: Keys.thermalThreshold)
            d.set(initialBloatThresholdMB, forKey: Keys.bloatThresholdMB)
            d.set(initialDiskThreshold, forKey: Keys.diskThreshold)
            d.set(true, forKey: Keys.migratedV2)
        }
    }

    func resetSettings() {
        memory = true
        disk = true
        favoriteExit = true
        thermal = true
        bloat = true
        appUpdate = true
        memoryThreshold = AlertState.memoryUsedFraction
        thermalThreshold = AlertState.thermalTriggerCelsius
        bloatThresholdMB = 500
        diskThreshold = 0.90
    }

    func enableAll() {
        memory = true
        disk = true
        favoriteExit = true
        thermal = true
        bloat = true
        appUpdate = true
        requestIfNeeded()
    }

    var anyEnabled: Bool {
        memory || disk || favoriteExit || thermal || bloat || appUpdate || watchdog.alertOnMemory || watchdog.alertOnCPU || watchdog.autoKillEnabled
    }

    func start(observing store: ProjectStore) {
        self.store = store
        cancellable = store.$state
            .map(\.lastScan)
            .removeDuplicates()
            .sink { [weak self] _ in Task { @MainActor in self?.evaluate() } }

        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }

        registerNotificationCategories()
        UNUserNotificationCenter.current().delegate = self
        requestIfNeeded()
        refreshAuthorization()
    }

    private func registerNotificationCategories() {
        let killAction = UNNotificationAction(
            identifier: "TERMINATE_PID",
            title: L10n.shared.watchdogActionKillNow,
            options: [.destructive]
        )
        let overloadCategory = UNNotificationCategory(
            identifier: "PROCESS_OVERLOAD",
            actions: [killAction],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([overloadCategory])
    }

    // MARK: - UNUserNotificationCenterDelegate (Foreground Popups & Direct Click)

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        // Force prominent banner and sound even if Pharos is the active frontmost app
        completionHandler([.banner, .list, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier
        let actionID = response.actionIdentifier
        let pidVal = response.notification.request.content.userInfo["pid"] as? Int
        Task { @MainActor in
            if actionID == "TERMINATE_PID", let pidVal, pidVal > 1 {
                Notifier.shared.store?.terminateCulprit(pid: Int32(pidVal))
                Notifier.shared.markMatchingHistoryRead(prefix: identifier)
            } else {
                Notifier.shared.handleNotificationClick(identifier: identifier)
            }
        }
        completionHandler()
    }

    func handleNotificationClick(identifier: String) {
        AppDelegate.shared?.showMainWindow()

        if identifier.hasPrefix("memory") {
            WindowRouter.shared.request = .systemMemory
            dismissInAppAlert(id: "memory")
        } else if identifier.hasPrefix("bloat") {
            WindowRouter.shared.request = .systemMemory
            dismissInAppAlert(id: "bloat")
        } else if identifier.hasPrefix("proc-overload:") || identifier.hasPrefix("autokill:") {
            WindowRouter.shared.request = .systemMemory
            dismissInAppAlert(id: "process-overload")
            markMatchingHistoryRead(prefix: identifier)
        } else if identifier.hasPrefix("disk") {
            WindowRouter.shared.request = .diskCleanup
            dismissInAppAlert(id: "disk")
        } else if identifier.hasPrefix("thermal:clamshell-abort") {
            WindowRouter.shared.request = .thermals
            dismissInAppAlert(id: "clamshell-abort")
        } else if identifier.hasPrefix("thermal") {
            WindowRouter.shared.request = .thermals
            dismissInAppAlert(id: "thermal")
        } else if identifier.hasPrefix("favorite") {
            WindowRouter.shared.request = .portsOverview
            markMatchingHistoryRead(prefix: identifier)
        } else if identifier.hasPrefix("update") {
            WindowRouter.shared.request = .settings
            markMatchingHistoryRead(prefix: identifier)
        } else if identifier.hasPrefix("test:") {
            WindowRouter.shared.request = .settings
            markMatchingHistoryRead(prefix: identifier)
            dismissDemoToast()
        }
    }

    // MARK: - Evaluation & In-App Banners

    private func evaluate() {
        guard let store, store.lastScan != nil else { return }
        let workspaces = WorkspaceStore.shared
        let running = workspaces.running(in: store.projects)
        let stopped = store.stoppedByUser()
        let favorites = workspaces.favorites.map { (id: $0.id, name: $0.name, ports: $0.lastPorts) }
        let byUser = Set(workspaces.favorites.filter { f in
            stopped.contains { $0 == f.directory || $0.hasPrefix(f.directory + "/") }
        }.map(\.id))

        let chipPeak = store.thermals?.peakChipTemperature
        let topCulprit = store.thermalDiagnosis?.culprits.first?.name

        let diag = store.memoryDiagnosis
        let bloatInfo: (count: Int, reclaimableBytes: UInt64, topDaemon: String)?
        if diag.hasBloat {
            let topName = diag.bloatedItems.first?.daemon.primaryName ?? "daemon"
            bloatInfo = (count: diag.bloatedCount, reclaimableBytes: diag.reclaimableBytes, topDaemon: topName)
        } else {
            bloatInfo = nil
        }

        let bloatBytesThreshold = UInt64(bloatThresholdMB) * 1024 * 1024
        let alerts = state.update(
            memory: store.system,
            volumes: store.volumes,
            favorites: favorites,
            runningFavoriteIDs: Set(running.keys),
            stoppedByUser: byUser,
            peakChipTemperature: chipPeak,
            topCulpritName: topCulprit,
            daemonBloat: bloatInfo,
            diskThreshold: diskThreshold,
            memoryThreshold: memoryThreshold,
            thermalThreshold: thermalThreshold,
            daemonBloatThresholdBytes: bloatBytesThreshold
        )

        // 1. Record edge-triggered alerts into the in-app Notification Center & send macOS banners
        for alert in alerts {
            recordInHistory(alert)
            if anyEnabled && !denied {
                deliver(alert)
            }
        }

        // 2. Compute active in-app alerts
        computeActiveInAppAlerts(
            store: store,
            chipPeak: chipPeak,
            topCulprit: topCulprit,
            diag: diag
        )
    }

    private func computeActiveInAppAlerts(
        store: ProjectStore,
        chipPeak: Double?,
        topCulprit: String?,
        diag: MemoryDiagnosisReport
    ) {
        let l10n = L10n.shared
        var current: [ActiveAlertBanner] = []

        // 1. Thermal Overheat (user-configured threshold)
        if let temp = chipPeak, temp >= thermalThreshold {
            let id = "thermal"
            if !dismissedInAppAlertIDs.contains(id) {
                let rounded = Int(temp.rounded())
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: "thermometer.sun.fill",
                    title: l10n.inAppAlertThermalTitle(rounded),
                    subtitle: l10n.inAppAlertThermalSub(topCulprit ?? "high CPU load"),
                    level: temp >= max(95.0, thermalThreshold + 5.0) ? .critical : .warning,
                    targetItem: .thermals
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("thermal")
        }

        // 2. Memory Usage / Pressure Warning/Critical
        if let sys = store.system, sys.usedFraction >= memoryThreshold || sys.pressure == .critical {
            let id = "memory"
            if !dismissedInAppAlertIDs.contains(id) {
                let pct = Int((sys.usedFraction * 100).rounded())
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: "memorychip.fill",
                    title: l10n.inAppAlertMemoryTitle,
                    subtitle: l10n.inAppAlertMemorySub(pct),
                    level: (sys.pressure == .critical || sys.usedFraction >= max(0.92, memoryThreshold + 0.07)) ? .critical : .warning,
                    targetItem: .systemMemory
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("memory")
        }

        // 2.5 Single-Process Memory / CPU Overload (noise-reduced: ignore short tools / single-core cool tasks)
        let alertMemLimitBytes = UInt64(watchdog.alertMemoryGB) * 1024 * 1024 * 1024
        if let hotProc = store.cpuDiagnosis?.processes.first(where: { proc in
            let memHit = watchdog.alertOnMemory && proc.memoryBytes >= alertMemLimitBytes
            let cpuHit = watchdog.alertOnCPU
                && proc.elapsedTimeSeconds >= ProcessWatchdog.minCPUAlertUptimeSeconds
                && (proc.cpuPercent >= Double(watchdog.alertCPUPercent)
                    || (proc.cpuPercent >= 95.0 && (proc.isOrphan || (chipPeak ?? 0) >= 75.0)))
            return memHit || cpuHit
        }) {
            let id = "process-overload"
            if !dismissedInAppAlertIDs.contains(id) {
                let reason: WatchdogTriggerReason = {
                    let memHit = watchdog.alertOnMemory && hotProc.memoryBytes >= alertMemLimitBytes
                    let cpuHit = watchdog.alertOnCPU && hotProc.cpuPercent >= 95.0
                    return (memHit && cpuHit) ? .both : (memHit ? .memory : .cpu)
                }()
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: reason == .cpu ? "cpu.fill" : "memorychip.fill",
                    title: l10n.watchdogOverloadTitle(name: hotProc.name, pid: hotProc.pid),
                    subtitle: l10n.watchdogOverloadBody(
                        reason: reason,
                        memory: ByteFormat.short(hotProc.memoryBytes),
                        cpuPercent: Int(hotProc.cpuPercent.rounded()),
                        command: hotProc.fullCommand
                    ),
                    level: hotProc.memoryBytes >= alertMemLimitBytes ? .critical : .warning,
                    targetItem: .systemMemory
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("process-overload")
        }

        // 3. Daemon Bloat (user-configured MB threshold)
        let bloatLimitBytes = UInt64(bloatThresholdMB) * 1024 * 1024
        if diag.reclaimableBytes >= bloatLimitBytes {
            let id = "bloat"
            if !dismissedInAppAlertIDs.contains(id) {
                let top = diag.bloatedItems.first?.daemon.primaryName ?? "daemon"
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: "exclamationmark.triangle.fill",
                    title: l10n.inAppAlertBloatTitle,
                    subtitle: l10n.inAppAlertBloatSub(ByteFormat.short(diag.reclaimableBytes), top),
                    level: .warning,
                    targetItem: .systemMemory
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("bloat")
        }

        // 4. Startup Disk Space (≥ threshold)
        if let disk = store.volumes.first(where: { $0.kind == .startup }), disk.usedFraction >= diskThreshold {
            let id = "disk"
            if !dismissedInAppAlertIDs.contains(id) {
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: "internaldrive.fill",
                    title: l10n.inAppAlertDiskTitle(disk.name),
                    subtitle: l10n.inAppAlertDiskSub(ByteFormat.disk(disk.available)),
                    level: disk.usedFraction >= max(0.95, diskThreshold + 0.03) ? .critical : .warning,
                    targetItem: .diskCleanup
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("disk")
        }

        // 5. Clamshell Guard Emergency Abort
        if let abort = FanStore.shared.lastClamshellAbort {
            let id = "clamshell-abort"
            if !dismissedInAppAlertIDs.contains(id) {
                let sub: String
                switch abort {
                case .thermalRunaway(let c):
                    sub = l10n.clamshellAbortThermalMsg(Int(c.rounded()))
                case .lowBattery(let p):
                    sub = l10n.clamshellAbortBatteryMsg(p)
                case .heartbeatTimeout:
                    sub = l10n.clamshellAbortHeartbeatMsg
                }
                current.append(ActiveAlertBanner(
                    id: id,
                    icon: "flame.fill",
                    title: l10n.clamshellAbortBannerTitle,
                    subtitle: sub,
                    level: .critical,
                    targetItem: .thermals
                ))
            }
        } else {
            dismissedInAppAlertIDs.remove("clamshell-abort")
        }

        self.activeInAppAlerts = current
    }

    /// Deduplicated unread badge count across active alerts and unread timeline records.
    var unreadBadgeCount: Int {
        let unreadKeys = Set(history.records.filter { !$0.isRead }.map { Self.alertKey(forDedupeKey: $0.dedupeKey) })
        let extraActive = activeInAppAlerts.filter { !unreadKeys.contains($0.id) }.count
        return history.unreadCount + extraActive
    }

    func dismissInAppAlert(id: String) {
        dismissedInAppAlertIDs.insert(id)
        activeInAppAlerts.removeAll { $0.id == id }
        if id == "clamshell-abort" {
            FanStore.shared.dismissClamshellAbort()
        }
        markMatchingHistoryRead(alertID: id)
    }

    // MARK: - Notification History Center

    func markRead(id: String) {
        if let rec = history.records.first(where: { $0.id == id }) {
            let alertID = Self.alertKey(forDedupeKey: rec.dedupeKey)
            if activeInAppAlerts.contains(where: { $0.id == alertID }) {
                dismissedInAppAlertIDs.insert(alertID)
                activeInAppAlerts.removeAll { $0.id == alertID }
                if alertID == "clamshell-abort" {
                    FanStore.shared.dismissClamshellAbort()
                }
            }
            if rec.dedupeKey.hasPrefix("test:"), demoToastBanner?.id == rec.dedupeKey {
                demoToastTask?.cancel()
                demoToastTask = nil
                demoToastBanner = nil
            }
        }
        history.markRead(id: id)
        saveHistory()
    }

    func markAllRead() {
        for alert in activeInAppAlerts {
            dismissedInAppAlertIDs.insert(alert.id)
            if alert.id == "clamshell-abort" {
                FanStore.shared.dismissClamshellAbort()
            }
        }
        activeInAppAlerts.removeAll()
        demoToastTask?.cancel()
        demoToastTask = nil
        demoToastBanner = nil
        history.markAllRead()
        saveHistory()
    }

    func markMatchingHistoryRead(prefix: String) {
        var changed = false
        for rec in history.records where !rec.isRead && rec.dedupeKey.hasPrefix(prefix) {
            history.markRead(id: rec.id)
            changed = true
        }
        if changed { saveHistory() }
    }

    private func markMatchingHistoryRead(alertID: String) {
        var changed = false
        for rec in history.records where !rec.isRead && Self.alertKey(forDedupeKey: rec.dedupeKey) == alertID {
            history.markRead(id: rec.id)
            changed = true
        }
        if changed { saveHistory() }
    }

    private static func alertKey(forDedupeKey dedupeKey: String) -> String {
        if dedupeKey.hasPrefix("disk:") { return "disk" }
        if dedupeKey.hasPrefix("clamshell-abort") { return "clamshell-abort" }
        return dedupeKey
    }

    func removeHistory(id: String) {
        history.remove(id: id)
        saveHistory()
    }

    func clearHistory() {
        history.clear()
        saveHistory()
    }

    static func sidebarItem(for targetKey: String) -> MainWindowView.SidebarItem {
        switch targetKey {
        case "thermals": return .thermals
        case "systemMemory": return .systemMemory
        case "diskCleanup": return .diskCleanup
        case "portsOverview": return .portsOverview
        case "settings": return .settings
        default: return .portsOverview
        }
    }

    private func recordInHistory(_ alert: AlertState.Alert) {
        let l10n = L10n.shared
        let item: NotificationRecord
        switch alert {
        case .memoryPressure(let used, let total):
            item = NotificationRecord(
                dedupeKey: "memory",
                title: l10n.notifyMemoryTitle,
                subtitle: l10n.notifyMemoryBody(ByteFormat.short(used), ByteFormat.short(total)),
                icon: "memorychip.fill",
                isCritical: false,
                targetKey: "systemMemory"
            )
        case .diskAlmostFull(let name, let path, let available):
            item = NotificationRecord(
                dedupeKey: "disk:\(path)",
                title: l10n.notifyDiskTitle(name),
                subtitle: l10n.notifyDiskBody(ByteFormat.disk(available)),
                icon: "internaldrive.fill",
                isCritical: false,
                targetKey: "diskCleanup"
            )
        case .favoriteStopped(let fid, let name, let ports):
            item = NotificationRecord(
                dedupeKey: "favorite:\(fid)",
                title: l10n.notifyExitTitle(name),
                subtitle: l10n.notifyExitBody(ports.isEmpty ? "—" : ports.map { ":\($0)" }.joined(separator: " ")),
                icon: "star.slash.fill",
                isCritical: false,
                targetKey: "portsOverview"
            )
        case .thermalOverheat(let peakCelsius, let culpritName):
            item = NotificationRecord(
                dedupeKey: "thermal",
                title: l10n.notifyThermalTitle,
                subtitle: l10n.notifyThermalBody("\(Int(peakCelsius.rounded()))°C", culpritName),
                icon: "thermometer.sun.fill",
                isCritical: peakCelsius >= max(95.0, thermalThreshold + 5.0),
                targetKey: "thermals"
            )
        case .daemonBloat(let count, let reclaimableBytes, let topDaemon):
            item = NotificationRecord(
                dedupeKey: "bloat",
                title: l10n.notifyBloatTitle,
                subtitle: l10n.notifyBloatBody(count, ByteFormat.short(reclaimableBytes), topDaemon),
                icon: "exclamationmark.triangle.fill",
                isCritical: false,
                targetKey: "systemMemory"
            )
        }
        if history.record(item) {
            saveHistory()
        }
    }

    // MARK: - Delivery

    private func sendSystemNotification(
        id: String,
        title: String,
        body: String,
        categoryIdentifier: String? = nil,
        userInfo: [AnyHashable: Any] = [:],
        completion: (@Sendable (Error?) -> Void)? = nil
    ) {
        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        if let categoryIdentifier {
            content.categoryIdentifier = categoryIdentifier
        }
        if !userInfo.isEmpty {
            content.userInfo = userInfo
        }
        if #available(macOS 12.0, *) {
            content.interruptionLevel = .timeSensitive
        }
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: id, content: content, trigger: nil),
            withCompletionHandler: completion
        )
    }

    private func deliver(_ alert: AlertState.Alert) {
        let l10n = L10n.shared
        switch alert {
        case .memoryPressure(let used, let total):
            guard memory else { return }
            sendSystemNotification(id: "memory", title: l10n.notifyMemoryTitle, body: l10n.notifyMemoryBody(ByteFormat.short(used), ByteFormat.short(total)))
        case .diskAlmostFull(let name, let path, let available):
            guard disk else { return }
            sendSystemNotification(id: "disk:\(path)", title: l10n.notifyDiskTitle(name), body: l10n.notifyDiskBody(ByteFormat.disk(available)))
        case .favoriteStopped(let fid, let name, let ports):
            guard favoriteExit else { return }
            sendSystemNotification(
                id: "favorite:\(fid)",
                title: l10n.notifyExitTitle(name),
                body: l10n.notifyExitBody(ports.isEmpty ? "—" : ports.map { ":\($0)" }.joined(separator: " "))
            )
        case .thermalOverheat(let peakCelsius, let culpritName):
            guard thermal else { return }
            sendSystemNotification(id: "thermal", title: l10n.notifyThermalTitle, body: l10n.notifyThermalBody("\(Int(peakCelsius.rounded()))°C", culpritName))
        case .daemonBloat(let count, let reclaimableBytes, let topDaemon):
            guard bloat else { return }
            sendSystemNotification(id: "bloat", title: l10n.notifyBloatTitle, body: l10n.notifyBloatBody(count, ByteFormat.short(reclaimableBytes), topDaemon))
        }
    }

    public func notifyUpdateAvailable(version: String) {
        let l10n = L10n.shared
        if history.record(NotificationRecord(
            dedupeKey: "update:\(version)",
            title: l10n.notifyUpdateTitle(version),
            subtitle: l10n.notifyUpdateBody(version),
            icon: "sparkles",
            isCritical: false,
            targetKey: "settings"
        ), cooldown: 86_400) {
            saveHistory()
        }
        guard appUpdate, !denied else { return }
        sendSystemNotification(id: "update:\(version)", title: l10n.notifyUpdateTitle(version), body: l10n.notifyUpdateBody(version))
    }

    public func notifyClamshellAbort(_ reason: ClamshellAbortReason) {
        evaluate()
        let l10n = L10n.shared
        let body: String
        switch reason {
        case .thermalRunaway(let c):
            body = l10n.clamshellAbortThermalMsg(Int(c.rounded()))
        case .lowBattery(let p):
            body = l10n.clamshellAbortBatteryMsg(p)
        case .heartbeatTimeout:
            body = l10n.clamshellAbortHeartbeatMsg
        }
        if history.record(NotificationRecord(
            dedupeKey: "clamshell-abort:\(body)",
            title: l10n.clamshellAbortBannerTitle,
            subtitle: body,
            icon: "flame.fill",
            isCritical: true,
            targetKey: "thermals"
        ), cooldown: 10) {
            saveHistory()
        }
        guard !denied else { return }
        sendSystemNotification(id: "thermal:clamshell-abort", title: l10n.clamshellAbortBannerTitle, body: body)
    }

    public func notifyProcessOverload(_ alert: ProcessOverloadAlert) {
        let l10n = L10n.shared
        let title = l10n.watchdogOverloadTitle(name: alert.name, pid: alert.pid)
        let body = l10n.watchdogOverloadBody(
            reason: alert.reason,
            memory: ByteFormat.short(alert.memoryBytes),
            cpuPercent: Int(alert.cpuPercent.rounded()),
            command: alert.fullCommand
        )
        let key = "proc-overload:\(alert.pid):\(alert.reason.rawValue)"
        let cooldown: TimeInterval = alert.reason == .cpu ? 600 : 45
        if history.record(NotificationRecord(
            dedupeKey: key,
            title: title,
            subtitle: body,
            icon: alert.reason == .cpu ? "cpu.fill" : "memorychip.fill",
            isCritical: true,
            targetKey: "systemMemory"
        ), cooldown: cooldown) {
            saveHistory()
        }
        let enabled: Bool = {
            switch alert.reason {
            case .memory: return watchdog.alertOnMemory
            case .cpu: return watchdog.alertOnCPU
            case .both: return watchdog.alertOnMemory || watchdog.alertOnCPU
            }
        }()
        guard enabled, !denied else { return }
        registerNotificationCategories()
        sendSystemNotification(
            id: key,
            title: title,
            body: body,
            categoryIdentifier: "PROCESS_OVERLOAD",
            userInfo: ["pid": Int(alert.pid)]
        )
    }

    public func recordAutoKill(_ entry: AutoKillAuditEntry) {
        autoKillAuditLog.insert(entry, at: 0)
        if autoKillAuditLog.count > 30 {
            autoKillAuditLog = Array(autoKillAuditLog.prefix(30))
        }
        saveWatchdogAuditLog()

        let l10n = L10n.shared
        let title = l10n.watchdogAutoKillTitle(name: entry.name, pid: entry.pid)
        let body = l10n.watchdogAutoKillBody(
            reason: entry.reason,
            memory: ByteFormat.short(entry.memoryBytes),
            cpuPercent: Int(entry.cpuPercent.rounded()),
            forceKilled: entry.forceKilled
        )
        let key = "autokill:\(entry.pid):\(entry.reason.rawValue)"
        if history.record(NotificationRecord(
            dedupeKey: key,
            title: title,
            subtitle: body,
            icon: "shield.checkmark.fill",
            isCritical: true,
            targetKey: "systemMemory"
        ), cooldown: 5) {
            saveHistory()
        }
        guard !denied else { return }
        sendSystemNotification(id: key, title: title, body: body)
    }

    public func clearAutoKillAuditLog() {
        autoKillAuditLog.removeAll()
        saveWatchdogAuditLog()
    }

    public func dismissDemoToast(markRead: Bool = false) {
        if markRead, let id = demoToastBanner?.id {
            markMatchingHistoryRead(prefix: id)
        }
        demoToastTask?.cancel()
        demoToastTask = nil
        demoToastBanner = nil
    }

    public func sendTestNotification() {
        requestIfNeeded()

        let l10n = L10n.shared
        let toastID = "test:\(UUID().uuidString)"
        if history.record(NotificationRecord(
            dedupeKey: toastID,
            title: l10n.testNotificationTitle,
            subtitle: l10n.testNotificationBody,
            icon: "bell.badge.fill",
            isCritical: false,
            targetKey: "settings"
        ), cooldown: 0) {
            saveHistory()
        }

        // Surface bottom floating morphing pill preview in-app with 4.2s auto-collapse
        demoToastTask?.cancel()
        demoToastBanner = ActiveAlertBanner(
            id: toastID,
            icon: "bell.badge.fill",
            title: l10n.testNotificationTitle,
            subtitle: l10n.testNotificationBody,
            level: .info,
            targetItem: .settings
        )
        demoToastTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_200_000_000)
            guard !Task.isCancelled else { return }
            self?.demoToastBanner = nil
        }

        sendSystemNotification(
            id: toastID,
            title: l10n.testNotificationTitle,
            body: l10n.testNotificationBody
        ) { [weak self] error in
            if error == nil {
                Task { @MainActor in
                    self?.testNotificationDelivered = true
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    self?.testNotificationDelivered = false
                }
            }
        }
    }

    private func requestIfNeeded() {
        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }
        guard anyEnabled else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in
            Task { @MainActor in self?.denied = !granted }
        }
    }

    func refreshAuthorization() {
        guard Bundle.main.bundleIdentifier != nil, Bundle.main.bundleURL.pathExtension == "app" else {
            return
        }
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let off = settings.authorizationStatus == .denied
            Task { @MainActor in self?.denied = off }
        }
    }

    private func save(_ value: Bool, _ key: String) { UserDefaults.standard.set(value, forKey: key) }
    private func saveDouble(_ value: Double, _ key: String) { UserDefaults.standard.set(value, forKey: key) }
    private func saveHistory() {
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Keys.history)
        }
    }
    private func saveWatchdogConfig() {
        if let data = try? JSONEncoder().encode(watchdog) {
            UserDefaults.standard.set(data, forKey: Keys.watchdog)
        }
    }
    private func saveWatchdogAuditLog() {
        if let data = try? JSONEncoder().encode(autoKillAuditLog) {
            UserDefaults.standard.set(data, forKey: Keys.watchdogAudit)
        }
    }
}
