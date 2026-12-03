import Foundation

/// Scope limiting which user processes may be automatically terminated by `ProcessWatchdog`.
public enum WatchdogScope: String, Codable, CaseIterable, Sendable {
    /// Only script/CLI runtimes without listening ports (e.g. `python`, `node`, `sh`, `ffmpeg`).
    /// Never terminates GUI apps in `/Applications` or listening dev/API servers.
    case scriptsOnly
    /// Any user process outside the built-in protected system/IDE/database/browser safelist.
    case unprotectedProcesses
}

/// Reason why a process triggered a watchdog alert or automatic termination.
public enum WatchdogTriggerReason: String, Codable, Equatable, Sendable {
    case memory
    case cpu
    case both
}

/// Configuration for single-process overload alerts and automatic process termination.
public struct WatchdogRuleConfig: Equatable, Codable, Sendable {
    public var autoKillEnabled: Bool
    public var scope: WatchdogScope
    public var autoKillOnMemory: Bool
    public var memoryTriggerGB: Int {
        didSet { memoryTriggerGB = Self.clampMemoryGB(memoryTriggerGB) }
    }
    public var autoKillOnCPU: Bool
    public var cpuTriggerPercent: Int {
        didSet { cpuTriggerPercent = Self.clampCPUPercent(cpuTriggerPercent) }
    }
    public var sustainedTicksRequired: Int {
        didSet { sustainedTicksRequired = Self.clampSustainedTicks(sustainedTicksRequired) }
    }
    public var alertOnMemory: Bool
    public var alertMemoryGB: Int {
        didSet { alertMemoryGB = Self.clampMemoryGB(alertMemoryGB) }
    }
    public var alertOnCPU: Bool
    public var alertCPUPercent: Int {
        didSet { alertCPUPercent = Self.clampAlertCPUPercent(alertCPUPercent) }
    }

    public static let defaultMemoryTriggerGB = 24
    public static let defaultCPUTriggerPercent = 95
    public static let defaultSustainedTicks = 3
    public static let defaultAlertMemoryGB = 16
    public static let defaultAlertCPUPercent = 200

    public init(
        autoKillEnabled: Bool = false,
        scope: WatchdogScope = .scriptsOnly,
        autoKillOnMemory: Bool = true,
        memoryTriggerGB: Int = WatchdogRuleConfig.defaultMemoryTriggerGB,
        autoKillOnCPU: Bool = true,
        cpuTriggerPercent: Int = WatchdogRuleConfig.defaultCPUTriggerPercent,
        sustainedTicksRequired: Int = WatchdogRuleConfig.defaultSustainedTicks,
        alertOnMemory: Bool = true,
        alertMemoryGB: Int = WatchdogRuleConfig.defaultAlertMemoryGB,
        alertOnCPU: Bool = true,
        alertCPUPercent: Int = WatchdogRuleConfig.defaultAlertCPUPercent
    ) {
        self.autoKillEnabled = autoKillEnabled
        self.scope = scope
        self.autoKillOnMemory = autoKillOnMemory
        self.memoryTriggerGB = Self.clampMemoryGB(memoryTriggerGB)
        self.autoKillOnCPU = autoKillOnCPU
        self.cpuTriggerPercent = Self.clampCPUPercent(cpuTriggerPercent)
        self.sustainedTicksRequired = Self.clampSustainedTicks(sustainedTicksRequired)
        self.alertOnMemory = alertOnMemory
        self.alertMemoryGB = Self.clampMemoryGB(alertMemoryGB)
        self.alertOnCPU = alertOnCPU
        self.alertCPUPercent = Self.clampAlertCPUPercent(alertCPUPercent)
    }

    private enum CodingKeys: String, CodingKey {
        case autoKillEnabled, scope, autoKillOnMemory, memoryTriggerGB
        case autoKillOnCPU, cpuTriggerPercent, sustainedTicksRequired
        case alertOnMemory, alertMemoryGB, alertOnCPU, alertCPUPercent
        case alertEnabled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        autoKillEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoKillEnabled) ?? false
        scope = try c.decodeIfPresent(WatchdogScope.self, forKey: .scope) ?? .scriptsOnly
        autoKillOnMemory = try c.decodeIfPresent(Bool.self, forKey: .autoKillOnMemory) ?? true
        memoryTriggerGB = Self.clampMemoryGB(try c.decodeIfPresent(Int.self, forKey: .memoryTriggerGB) ?? Self.defaultMemoryTriggerGB)
        autoKillOnCPU = try c.decodeIfPresent(Bool.self, forKey: .autoKillOnCPU) ?? true
        cpuTriggerPercent = Self.clampCPUPercent(try c.decodeIfPresent(Int.self, forKey: .cpuTriggerPercent) ?? Self.defaultCPUTriggerPercent)
        sustainedTicksRequired = Self.clampSustainedTicks(try c.decodeIfPresent(Int.self, forKey: .sustainedTicksRequired) ?? Self.defaultSustainedTicks)
        let legacyAlertEnabled = try c.decodeIfPresent(Bool.self, forKey: .alertEnabled) ?? true
        alertOnMemory = try c.decodeIfPresent(Bool.self, forKey: .alertOnMemory) ?? legacyAlertEnabled
        alertMemoryGB = Self.clampMemoryGB(try c.decodeIfPresent(Int.self, forKey: .alertMemoryGB) ?? Self.defaultAlertMemoryGB)
        alertOnCPU = try c.decodeIfPresent(Bool.self, forKey: .alertOnCPU) ?? legacyAlertEnabled
        alertCPUPercent = Self.clampAlertCPUPercent(try c.decodeIfPresent(Int.self, forKey: .alertCPUPercent) ?? Self.defaultAlertCPUPercent)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(autoKillEnabled, forKey: .autoKillEnabled)
        try c.encode(scope, forKey: .scope)
        try c.encode(autoKillOnMemory, forKey: .autoKillOnMemory)
        try c.encode(memoryTriggerGB, forKey: .memoryTriggerGB)
        try c.encode(autoKillOnCPU, forKey: .autoKillOnCPU)
        try c.encode(cpuTriggerPercent, forKey: .cpuTriggerPercent)
        try c.encode(sustainedTicksRequired, forKey: .sustainedTicksRequired)
        try c.encode(alertOnMemory, forKey: .alertOnMemory)
        try c.encode(alertMemoryGB, forKey: .alertMemoryGB)
        try c.encode(alertOnCPU, forKey: .alertOnCPU)
        try c.encode(alertCPUPercent, forKey: .alertCPUPercent)
    }

    public static func clampMemoryGB(_ value: Int) -> Int {
        min(max(value, 4), 128)
    }

    public static func clampCPUPercent(_ value: Int) -> Int {
        min(max(value, 70), 400)
    }

    public static func clampAlertCPUPercent(_ value: Int) -> Int {
        min(max(value, 100), 400)
    }

    public static func clampSustainedTicks(_ value: Int) -> Int {
        min(max(value, 1), 12)
    }
}

/// Real-time alert raised when a single process enters overload territory (or escalates).
public struct ProcessOverloadAlert: Equatable, Sendable {
    public let pid: Int32
    public let name: String
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let reason: WatchdogTriggerReason
    public let fullCommand: String
    public let workingDirectory: String?

    public init(
        pid: Int32,
        name: String,
        cpuPercent: Double,
        memoryBytes: UInt64,
        reason: WatchdogTriggerReason,
        fullCommand: String,
        workingDirectory: String?
    ) {
        self.pid = pid
        self.name = name
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.reason = reason
        self.fullCommand = fullCommand
        self.workingDirectory = workingDirectory
    }
}

/// Process selected for automated graceful-then-force termination.
public struct WatchdogKillTarget: Equatable, Sendable {
    public let pid: Int32
    public let name: String
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let reason: WatchdogTriggerReason
    public let fullCommand: String
    public let workingDirectory: String?

    public init(
        pid: Int32,
        name: String,
        cpuPercent: Double,
        memoryBytes: UInt64,
        reason: WatchdogTriggerReason,
        fullCommand: String,
        workingDirectory: String?
    ) {
        self.pid = pid
        self.name = name
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.reason = reason
        self.fullCommand = fullCommand
        self.workingDirectory = workingDirectory
    }
}

/// Recorded audit log entry for an automatically terminated runaway process.
public struct AutoKillAuditEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let pid: Int32
    public let name: String
    public let cpuPercent: Double
    public let memoryBytes: UInt64
    public let reason: WatchdogTriggerReason
    public let fullCommand: String
    public let workingDirectory: String?
    public let forceKilled: Bool
    public let timestamp: Date

    public init(
        id: String = UUID().uuidString,
        pid: Int32,
        name: String,
        cpuPercent: Double,
        memoryBytes: UInt64,
        reason: WatchdogTriggerReason,
        fullCommand: String,
        workingDirectory: String?,
        forceKilled: Bool,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.pid = pid
        self.name = name
        self.cpuPercent = cpuPercent
        self.memoryBytes = memoryBytes
        self.reason = reason
        self.fullCommand = fullCommand
        self.workingDirectory = workingDirectory
        self.forceKilled = forceKilled
        self.timestamp = timestamp
    }
}

/// Pure, unit-testable state machine tracking per-process CPU/memory strikes,
/// tiered overload escalation alerts, and safe Auto-Kill target selection.
public struct ProcessWatchdog: Sendable {
    private struct TrackedProcess: Equatable, Sendable {
        let startStampMs: Int64
        var cpuKillTicks: Int = 0
        var memoryKillTicks: Int = 0
        var firstCpuAlertBreachAt: Date? = nil
        var cpuAlerted: Bool = false
        var lastAlertedMemoryStepGB: Int = 0
    }

    public static let minCPUAlertUptimeSeconds: TimeInterval = 120
    public static let sustainedCPUAlertSeconds: TimeInterval = 60

    public struct Evaluation: Equatable, Sendable {
        public let alerts: [ProcessOverloadAlert]
        public let killTargets: [WatchdogKillTarget]
    }

    private var tracked: [Int32: TrackedProcess] = [:]

    public init() {}

    /// Core OS & user-session services that must never be killed by automated guards.
    private static let systemProtectedNames: Set<String> = [
        "launchd", "windowserver", "loginwindow", "coreaudiod", "kernel_task",
        "pharos", "systemuiserver", "dock", "finder", "mds", "mds_stores",
        "mdworker", "mdworker_shared", "cfprefsd", "distnoted", "trustd",
        "securityd", "usernoted", "bluetoothd", "airportd", "symptomsd",
        "spotlight", "bird", "cloudd"
    ]

    /// Stateful databases, host IDEs, terminals, proxies, and browsers protected from Auto-Kill.
    private static let hostAndServiceProtectedPrefixes: [String] = [
        "mysqld", "postgres", "postmaster", "mongod", "redis-server", "mariadb", "clickhouse",
        "antigravity", "visual studio code", "code", "cursor", "windsurf", "trae", "xcode",
        "terminal", "iterm", "ghostty", "warp", "grok", "claude", "codex",
        "mihomo", "clash", "sing-box",
        "google chrome", "safari", "firefox", "arc", "brave browser", "microsoft edge", "chromium"
    ]

    private static let scriptOrCLITokens: [String] = [
        "python", "node", "ruby", "deno", "bun", "sh", "zsh", "bash", "dash", "fish",
        "perl", "php", "ffmpeg", "ffprobe", "pytest", "vite", "webpack", "esbuild",
        "llama", "whisper", "java"
    ]

    /// Normal build tools and short-lived CLI utilities whose single-core 99% CPU bursts
    /// are expected work and should not trigger noisy CPU desktop popups.
    private static let quietCPUNotificationTools: Set<String> = [
        "swift-frontend", "swift", "swift-build", "swift-package", "clang", "clang++",
        "rustc", "cargo", "xcodebuild", "ld", "dsymutil", "strip", "codesign", "actool", "ibtool",
        "grep", "egrep", "fgrep", "rg", "ugrep", "bfs", "find", "fd", "ag",
        "tar", "gzip", "bzip2", "xz", "zip", "unzip", "hdiutil", "make", "ninja", "cmake", "git"
    ]

    public static func isQuietCPUNotificationTool(_ process: ProcessSnapshot) -> Bool {
        let lower = process.name.lowercased()
        return quietCPUNotificationTools.contains(lower)
    }

    public static func isSystemProtected(_ process: ProcessSnapshot, selfPID: Int32 = getpid()) -> Bool {
        if process.pid <= 1 || process.pid == selfPID { return true }
        let lower = process.name.lowercased()
        return systemProtectedNames.contains(lower)
    }

    public static func isScriptOrCLI(_ process: ProcessSnapshot) -> Bool {
        let lower = process.name.lowercased()
        // Never match GUI applications shipped under /Applications/ (Homebrew Python lives in /opt/homebrew/).
        if let exe = process.executablePath, exe.hasPrefix("/Applications/") {
            return false
        }
        return scriptOrCLITokens.contains { token in
            if token == "sh" {
                return lower == "sh"
            }
            return lower.contains(token)
        }
    }

    public static func isAutoKillEligible(
        _ process: ProcessSnapshot,
        scope: WatchdogScope,
        favoriteDirectories: Set<String> = [],
        selfPID: Int32 = getpid()
    ) -> Bool {
        if isSystemProtected(process, selfPID: selfPID) { return false }

        let lower = process.name.lowercased()
        if hostAndServiceProtectedPrefixes.contains(where: { lower == $0 || lower.hasPrefix($0 + " ") || lower.hasPrefix($0 + "-") }) {
            return false
        }

        // Favorite running servers / listening projects remain protected.
        if let cwd = process.cwd, !process.ports.isEmpty {
            let normCwd = WorkspaceMatcher.normalize(cwd)
            if favoriteDirectories.contains(where: { fav in
                let normFav = WorkspaceMatcher.normalize(fav)
                return normCwd == normFav || normCwd.hasPrefix(normFav + "/")
            }) {
                return false
            }
        }

        switch scope {
        case .scriptsOnly:
            return process.ports.isEmpty && isScriptOrCLI(process)
        case .unprotectedProcesses:
            if let exe = process.executablePath, exe.hasPrefix("/System/") || exe.hasPrefix("/usr/libexec/") {
                return false
            }
            return true
        }
    }

    public mutating func evaluate(
        processes: [ProcessSnapshot],
        cpuPercentByPID: [Int32: Double],
        config: WatchdogRuleConfig,
        chipTemperature: Double? = nil,
        now: Date = Date(),
        favoriteDirectories: Set<String> = [],
        terminatingPIDs: Set<Int32> = [],
        selfPID: Int32 = getpid()
    ) -> Evaluation {
        let activePIDs = Set(processes.map(\.pid))
        tracked = tracked.filter { activePIDs.contains($0.key) }
        var processByPID: [Int32: ProcessSnapshot] = [:]
        processByPID.reserveCapacity(processes.count)
        for p in processes {
            processByPID[p.pid] = p
        }

        let memKillBytes = UInt64(config.memoryTriggerGB) * 1024 * 1024 * 1024
        let memKillReleaseBytes = memKillBytes * 9 / 10
        let cpuKillThresh = Double(config.cpuTriggerPercent)
        let cpuKillReleaseThresh = cpuKillThresh * 0.85

        let alertMemStepBytes = UInt64(config.alertMemoryGB) * 1024 * 1024 * 1024
        let alertMultiCoreCPUThresh = Double(config.alertCPUPercent)
        let isHotChip = (chipTemperature ?? 0) >= 75.0

        var alerts: [ProcessOverloadAlert] = []
        var killTargets: [WatchdogKillTarget] = []

        for p in processes {
            guard !Self.isSystemProtected(p, selfPID: selfPID) else { continue }
            guard !terminatingPIDs.contains(p.pid) else { continue }

            let cpu = p.cpuPercent ?? cpuPercentByPID[p.pid] ?? 0.0
            let stampMs = Int64((p.startTime?.timeIntervalSince1970 ?? 0) * 1000.0)
            var state = tracked[p.pid].flatMap { $0.startStampMs == stampMs ? $0 : nil }
                ?? TrackedProcess(startStampMs: stampMs)

            // 1. Update Auto-Kill strike counters
            let memBreached = config.autoKillEnabled && config.autoKillOnMemory && p.memoryBytes >= memKillBytes
            if memBreached {
                state.memoryKillTicks += 1
            } else if p.memoryBytes < memKillReleaseBytes || !config.autoKillEnabled || !config.autoKillOnMemory {
                state.memoryKillTicks = 0
            }

            let cpuBreached = config.autoKillEnabled && config.autoKillOnCPU && cpu >= cpuKillThresh
            if cpuBreached {
                state.cpuKillTicks += 1
            } else if cpu < cpuKillReleaseThresh || !config.autoKillEnabled || !config.autoKillOnCPU {
                state.cpuKillTicks = 0
            }

            // 2. Single-Process Memory Escalating Overload Alerts (tiered 16G -> 32G -> 48G...)
            let memAlertReady = config.alertOnMemory && p.memoryBytes >= alertMemStepBytes
            let currentStepGB: Int = memAlertReady ? Int(p.memoryBytes / alertMemStepBytes) * config.alertMemoryGB : 0
            let memEscalated = memAlertReady && currentStepGB > state.lastAlertedMemoryStepGB

            // 3. Noise-reduced CPU Alert: require uptime >= 2m, non-build/search CLI, sustained >= 60s,
            // and either multi-core load (>= alertCPUPercent) OR single-core >= 95% when hot or orphaned.
            let elapsed = p.elapsedTime ?? (p.startTime.map { max(0, now.timeIntervalSince($0)) } ?? Self.minCPUAlertUptimeSeconds)
            let isOrphan = CPUDoctor.hasDetachedOrphanAncestor(p, byPID: processByPID)
            let cpuHighEnough = (cpu >= alertMultiCoreCPUThresh) || (cpu >= 95.0 && (isOrphan || isHotChip))
            let cpuEligibleForAlert = config.alertOnCPU
                && !Self.isQuietCPUNotificationTool(p)
                && elapsed >= Self.minCPUAlertUptimeSeconds

            var cpuEscalated = false
            if cpuEligibleForAlert && cpuHighEnough {
                let firstAt = state.firstCpuAlertBreachAt ?? now
                if state.firstCpuAlertBreachAt == nil {
                    state.firstCpuAlertBreachAt = firstAt
                }
                if !state.cpuAlerted && now.timeIntervalSince(firstAt) >= Self.sustainedCPUAlertSeconds {
                    cpuEscalated = true
                }
            } else if cpu < 80.0 || !cpuEligibleForAlert {
                state.firstCpuAlertBreachAt = nil
                state.cpuAlerted = false
            }

            var willAutoKill = false
            var killReason: WatchdogTriggerReason?
            if config.autoKillEnabled,
               Self.isAutoKillEligible(p, scope: config.scope, favoriteDirectories: favoriteDirectories, selfPID: selfPID) {
                let memHit = config.autoKillOnMemory && state.memoryKillTicks >= config.sustainedTicksRequired
                let cpuHit = config.autoKillOnCPU && state.cpuKillTicks >= config.sustainedTicksRequired
                if memHit && cpuHit {
                    willAutoKill = true
                    killReason = .both
                } else if memHit {
                    willAutoKill = true
                    killReason = .memory
                } else if cpuHit {
                    willAutoKill = true
                    killReason = .cpu
                }
            }

            if willAutoKill, let killReason {
                let resolved = resolveDetails(for: p)
                killTargets.append(WatchdogKillTarget(
                    pid: p.pid,
                    name: p.name,
                    cpuPercent: cpu,
                    memoryBytes: p.memoryBytes,
                    reason: killReason,
                    fullCommand: resolved.command,
                    workingDirectory: resolved.cwd
                ))
            } else if memEscalated || cpuEscalated {
                if memEscalated { state.lastAlertedMemoryStepGB = currentStepGB }
                if cpuEscalated { state.cpuAlerted = true }
                let reason: WatchdogTriggerReason = (memEscalated && cpuEscalated) ? .both : (memEscalated ? .memory : .cpu)
                let resolved = resolveDetails(for: p)
                alerts.append(ProcessOverloadAlert(
                    pid: p.pid,
                    name: p.name,
                    cpuPercent: cpu,
                    memoryBytes: p.memoryBytes,
                    reason: reason,
                    fullCommand: resolved.command,
                    workingDirectory: resolved.cwd
                ))
            }

            tracked[p.pid] = state
        }

        return Evaluation(alerts: alerts, killTargets: killTargets)
    }

    private func resolveDetails(for p: ProcessSnapshot) -> (command: String, cwd: String?) {
        var cmd = p.fullCommand
        if cmd == p.name {
            let liveArgs = ProcessScanner.arguments(p.pid)
            if !liveArgs.isEmpty {
                cmd = liveArgs.joined(separator: " ")
            }
        }
        let cwd = p.cwd ?? ProcessScanner.currentDirectory(p.pid)
        return (cmd, cwd)
    }
}
