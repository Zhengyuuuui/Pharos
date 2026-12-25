import Darwin
import Foundation
import PharosCore

// pharos-fand: the only part of Pharos that runs as root. Installed by the
// user from the Fans & Temperature page (admin password), launched by launchd from
// /Library/LaunchDaemons/local.pharos.fand.plist.
//
// It accepts only the commands in `FanProtocol` over a 0600 Unix socket owned
// by the installing user, and re-evaluates `FanPolicy` every second:
//   - fans are never left pinned: no heartbeat for 15 s → back to macOS
//   - any CPU/GPU sensor ≥ 95 °C → every fan to max until < 88 °C
//   - on exit (SIGTERM from launchd / uninstall) → back to macOS
// Unlock sequence from agoodkind/macos-smc-fan research (MIT).

setvbuf(stdout, nil, _IOLBF, 0)
private let logDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return f
}()
private let logLock = NSLock()

func log(_ s: String) {
    let ts: String
    logLock.lock()
    ts = logDateFormatter.string(from: Date())
    logLock.unlock()
    print("[\(ts)] pharos-fand: \(s)")
}

guard getuid() == 0 else {
    log("must run as root (installed from Pharos → Fans & Temperature → Install Fan Control)")
    exit(1)
}
guard CommandLine.arguments.count == 2, let ownerUID = uid_t(CommandLine.arguments[1]) else {
    log("usage: pharos-fand <uid allowed to connect>")
    exit(2)
}
guard let smc = SMCClient() else {
    log("cannot open AppleSMC")
    exit(1)
}

if rotateLogIfNeeded(path: FanHelperInstall.logPath) {
    log("rotated log file \(FanHelperInstall.logPath): truncated to last \(LogRotation.defaultKeepBytes / 1024) KB")
}

final class FanDaemon: @unchecked Sendable {
    private let smc: SMCClient
    /// Protects in-memory command/status state ONLY (microseconds; never held across SMC or `pmset` calls).
    private let stateLock = NSLock()
    /// Serialises all hardware reads/writes (`SMC`, `BatteryScanner`, `pmset`) without blocking socket replies.
    private let hwQueue = DispatchQueue(label: "local.pharos.fand.hw")

    private var desiredRequest: FanRequest = .system
    private var confirmedRequest: FanRequest = .system
    private var applyPhase: FanApplyPhase = .idle
    private var requestGeneration: UInt64 = 0
    private var takeoverStartedAt: Date?
    private var lastHeartbeat: Date?
    private var overheating = false
    private var unsupported = false

    // Clamshell Guard state
    private var clamshellConfig = ClamshellConfig(enabled: false)
    private var sleepDisabledApplied = false
    private var clamshellAbort: ClamshellAbortReason?

    // Coalescing flags protected by `stateLock`
    private var hwStepQueued = false
    private var scheduledRetryGeneration: UInt64?

    // Hardware-queue-only state (touched solely on `hwQueue`)
    private var policy = FanPolicy.State()
    private var clamshellState = ClamshellPolicy.State()
    private var holding = false
    private var lastLockedFanCount: Int?
    private let modeTemplate: String?
    private let hasForceMask: Bool
    private let hasUnlock: Bool

    init(smc: SMCClient) {
        self.smc = smc
        modeTemplate = smc.exists("F0md") ? "F%dmd" : (smc.exists("F0Md") ? "F%dMd" : nil)
        hasForceMask = modeTemplate == nil && smc.exists("FS! ")
        hasUnlock = smc.exists("Ftst")
    }

    // MARK: Commands (socket threads — non-blocking)

    func handle(_ command: FanProtocol.Command) -> FanProtocol.Reply {
        stateLock.lock()
        var scheduleNow = false
        switch command {
        case .status:
            break
        case .heartbeat:
            lastHeartbeat = Date()
        case .set(let r):
            desiredRequest = r
            requestGeneration &+= 1
            lastHeartbeat = Date()
            unsupported = false
            scheduledRetryGeneration = nil
            if r == .system {
                takeoverStartedAt = nil
                let needsRelease = (confirmedRequest != .system) || (applyPhase == .switching) || (applyPhase == .confirmed)
                applyPhase = needsRelease ? .switching : .idle
            } else {
                takeoverStartedAt = Date()
                applyPhase = .switching
            }
            scheduleNow = true
            log("request \(FanProtocol.encode(.set(r)))")
        case .setClamshell(let cfg):
            clamshellConfig = cfg
            clamshellState = ClamshellPolicy.State()
            lastHeartbeat = Date()
            if cfg.enabled {
                clamshellAbort = nil
                if cfg.proactiveFanControl, desiredRequest == .system, applyPhase != .confirmed {
                    takeoverStartedAt = takeoverStartedAt ?? Date()
                }
            } else if desiredRequest == .system {
                takeoverStartedAt = nil
            }
            scheduleNow = true
            log("clamshell \(FanProtocol.encode(.setClamshell(cfg)))")
        case .clearClamshellAbort:
            clamshellAbort = nil
        }

        let reply = FanProtocol.Reply(
            ok: true,
            request: desiredRequest,
            confirmedRequest: confirmedRequest,
            applyPhase: applyPhase,
            requestGeneration: requestGeneration,
            overheating: overheating,
            unsupported: unsupported,
            clamshellEnabled: clamshellConfig.enabled,
            sleepDisabledApplied: sleepDisabledApplied,
            clamshellAbort: clamshellAbort
        )
        if scheduleNow && !hwStepQueued {
            hwStepQueued = true
            hwQueue.async { [weak self] in self?.runHardwareStep() }
        }
        stateLock.unlock()
        return reply
    }

    /// Periodic 1s timer entry point: coalesces onto `hwQueue` without blocking callers.
    func tick() {
        scheduleHardwareStep()
    }

    private func scheduleHardwareStep() {
        stateLock.lock()
        let shouldEnqueue = !hwStepQueued
        if shouldEnqueue {
            hwStepQueued = true
        }
        stateLock.unlock()
        if shouldEnqueue {
            hwQueue.async { [weak self] in self?.runHardwareStep() }
        }
    }

    private func scheduleSwitchingRetry(generation: UInt64, delay: TimeInterval = 0.25) {
        stateLock.lock()
        let alreadyPending = (scheduledRetryGeneration == generation)
        if !alreadyPending {
            scheduledRetryGeneration = generation
        }
        stateLock.unlock()
        guard !alreadyPending else { return }

        hwQueue.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self else { return }
            self.stateLock.lock()
            let stillValid = (self.requestGeneration == generation && self.applyPhase == .switching)
            if self.scheduledRetryGeneration == generation {
                self.scheduledRetryGeneration = nil
            }
            let shouldRun = stillValid && !self.hwStepQueued
            if shouldRun {
                self.hwStepQueued = true
            }
            self.stateLock.unlock()
            if shouldRun {
                self.runHardwareStep()
            }
        }
    }

    // MARK: Serial hardware loop (`hwQueue` only)

    private struct StateSnapshot {
        let desiredRequest: FanRequest
        let requestGeneration: UInt64
        let takeoverStartedAt: Date?
        let lastHeartbeat: Date?
        let clamshellConfig: ClamshellConfig
        let sleepDisabledApplied: Bool
    }

    private func snapshotState() -> StateSnapshot {
        stateLock.lock()
        defer { stateLock.unlock() }
        hwStepQueued = false
        return StateSnapshot(
            desiredRequest: desiredRequest,
            requestGeneration: requestGeneration,
            takeoverStartedAt: takeoverStartedAt,
            lastHeartbeat: lastHeartbeat,
            clamshellConfig: clamshellConfig,
            sleepDisabledApplied: sleepDisabledApplied
        )
    }

    private func isCurrentGeneration(_ generation: UInt64) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return requestGeneration == generation
    }

    private func runHardwareStep() {
        let snapState = snapshotState()
        let thermals = Thermals.read(using: smc)
        let now = Date()

        // 1. Evaluate Clamshell Guard (works even on fanless Macs)
        var battPercent: Int? = nil
        var onAC = true
        if snapState.clamshellConfig.enabled, let batt = BatteryScanner.read() {
            battPercent = batt.currentPercent
            onAC = (batt.powerSource == .acPower)
        }
        let clamshellAction = ClamshellPolicy.decide(
            config: snapState.clamshellConfig,
            chipCelsius: thermals?.peakChipTemperature,
            batteryPercent: battPercent,
            isOnACPower: onAC,
            lastHeartbeat: snapState.lastHeartbeat,
            now: now,
            state: &clamshellState
        )
        switch clamshellAction {
        case .inactive:
            if snapState.sleepDisabledApplied {
                let applied = applySleepDisabledLocked(false, current: snapState.sleepDisabledApplied)
                stateLock.lock()
                sleepDisabledApplied = applied
                stateLock.unlock()
            }
        case .active:
            if !snapState.sleepDisabledApplied {
                let applied = applySleepDisabledLocked(true, current: snapState.sleepDisabledApplied)
                stateLock.lock()
                sleepDisabledApplied = applied
                stateLock.unlock()
            }
        case .heartbeatRestore:
            let applied = applySleepDisabledLocked(false, current: snapState.sleepDisabledApplied)
            stateLock.lock()
            clamshellConfig.enabled = false
            clamshellAbort = .heartbeatTimeout
            sleepDisabledApplied = applied
            stateLock.unlock()
            log("no heartbeat from Pharos — clamshell sleep restored")
        case .abort(let reason):
            log("EMERGENCY CLAMSHELL ABORT: \(reason) — restoring sleep & forcing sleepnow")
            let fanCount = thermals?.fans.count ?? Int(smc.readUInt8("FNum") ?? 0)
            if fanCount > 0 {
                releaseLocked(fans: fanCount)
            }
            let applied = applySleepDisabledLocked(false, current: snapState.sleepDisabledApplied, force: true)
            stateLock.lock()
            clamshellConfig.enabled = false
            clamshellAbort = reason
            desiredRequest = .system
            confirmedRequest = .system
            applyPhase = .idle
            takeoverStartedAt = nil
            requestGeneration &+= 1
            sleepDisabledApplied = applied
            stateLock.unlock()
            triggerSleepNow()
            return
        }

        // If user sent a new fan command while pmset/thermals ran, yield immediately to the new generation.
        guard isCurrentGeneration(snapState.requestGeneration) else {
            scheduleHardwareStep()
            return
        }

        // 2. Evaluate Fan Policy
        guard let thermals, !thermals.fans.isEmpty else { return }
        let proactive = snapState.clamshellConfig.enabled && snapState.clamshellConfig.proactiveFanControl
        let action = FanPolicy.decide(
            request: snapState.desiredRequest,
            fans: thermals.fans,
            chipCelsius: thermals.peakChipTemperature,
            lastHeartbeat: snapState.lastHeartbeat,
            now: now,
            state: &policy,
            clamshellProactive: proactive
        )

        switch action {
        case .release:
            let hadHold = holding || thermals.unlockEngaged || thermals.fans.contains(where: { $0.mode == .manual })
            if hadHold {
                releaseLocked(fans: thermals.fans.count)
            }
            let verify = hadHold ? Thermals.read(using: smc) : thermals
            let released = FanPolicy.isSystemControlConfirmed(
                fans: verify?.fans ?? [],
                unlockEngaged: verify?.unlockEngaged ?? false
            )
            if released {
                holding = false
                lastLockedFanCount = nil
            }

            let timedOut = snapState.desiredRequest != .system &&
                (snapState.lastHeartbeat.map { now.timeIntervalSince($0) > FanPolicy.heartbeatTimeout } ?? true)

            stateLock.lock()
            guard requestGeneration == snapState.requestGeneration else {
                stateLock.unlock()
                scheduleHardwareStep()
                return
            }
            overheating = false
            if timedOut {
                if hadHold { log("no heartbeat from Pharos — fans back to macOS") }
                desiredRequest = .system
                confirmedRequest = .system
                applyPhase = .idle
                takeoverStartedAt = nil
                policy = FanPolicy.State()
            } else if snapState.desiredRequest == .system {
                if released {
                    confirmedRequest = .system
                    applyPhase = .idle
                } else {
                    applyPhase = .switching
                }
            }
            let retryRelease = (applyPhase == .switching && snapState.desiredRequest == .system)
            stateLock.unlock()

            if retryRelease {
                scheduleSwitchingRetry(generation: snapState.requestGeneration)
            }

        case .hold(let targets):
            // Single non-blocking SMC attempt per tick (no multi-second lock hold!).
            if hasUnlock { _ = smc.write("Ftst", [1]) }
            if hasForceMask {
                let activeCount = min(targets.count, thermals.fans.count)
                let mask = UInt16((1 << min(activeCount, 16)) - 1)
                if thermals.fans.prefix(activeCount).contains(where: { $0.mode != .manual }) {
                    _ = smc.write("FS! ", [UInt8(mask >> 8), UInt8(mask & 0xFF)])
                }
            }
            for (i, rpm) in targets.enumerated() where i < thermals.fans.count {
                if let modeTemplate, thermals.fans[i].mode != .manual {
                    _ = smc.write(String(format: modeTemplate, i), [1])
                }
                if thermals.fans[i].targetRPM != rpm {
                    _ = smc.writeFloat("F\(i)Tg", Float(rpm))
                }
            }

            // Re-read actual SMC mode and target RPM (never wait for physical rotor RPM ramp-up).
            let verify = Thermals.read(using: smc)
            let confirmed = verify.map { FanPolicy.isHardwareConfirmed(fans: $0.fans, targets: targets) } ?? false

            // Always verify generation before committing hardware state or scheduling retry:
            // if user clicked back to `.system` mid-attempt, never overwrite `.system` or continue retrying!
            stateLock.lock()
            guard requestGeneration == snapState.requestGeneration else {
                stateLock.unlock()
                scheduleHardwareStep()
                return
            }
            overheating = policy.overheating

            if confirmed {
                let fanCount = verify?.fans.count ?? thermals.fans.count
                if !holding || lastLockedFanCount != fanCount {
                    log("manual mode locked for \(fanCount) fan(s)")
                    lastLockedFanCount = fanCount
                }
                holding = true
                confirmedRequest = snapState.desiredRequest
                applyPhase = .confirmed
                takeoverStartedAt = nil
                unsupported = false
                stateLock.unlock()
            } else {
                let start = snapState.takeoverStartedAt ?? now
                if takeoverStartedAt == nil { takeoverStartedAt = start }
                let elapsed = now.timeIntervalSince(start)
                if !holding && elapsed >= FanPolicy.takeoverTimeout {
                    stateLock.unlock()
                    releaseLocked(fans: thermals.fans.count)
                    let postRelease = Thermals.read(using: smc)
                    let releasedCleanly = FanPolicy.isSystemControlConfirmed(
                        fans: postRelease?.fans ?? [],
                        unlockEngaged: postRelease?.unlockEngaged ?? false
                    )
                    log("manual mode rejected by firmware after \(Int(elapsed.rounded()))s (released=\(releasedCleanly)) — left fans with macOS")
                    stateLock.lock()
                    if requestGeneration == snapState.requestGeneration {
                        desiredRequest = .system
                        confirmedRequest = .system
                        applyPhase = .rejectedReleased
                        unsupported = true
                        takeoverStartedAt = nil
                        policy = FanPolicy.State()
                    }
                    stateLock.unlock()
                } else {
                    if applyPhase != .confirmed {
                        applyPhase = .switching
                    }
                    stateLock.unlock()
                    scheduleSwitchingRetry(generation: snapState.requestGeneration)
                }
            }
        }
    }

    // MARK: pmset sleep control (`hwQueue`, root only)

    private func applySleepDisabledLocked(_ disable: Bool, current: Bool, force: Bool = false) -> Bool {
        guard force || current != disable else { return current }
        let ok = runPmset(["-a", "disablesleep", disable ? "1" : "0"])
        if ok {
            log("pmset disablesleep=\(disable ? 1 : 0)")
            return disable
        } else {
            log("pmset disablesleep=\(disable ? 1 : 0) failed")
            return current
        }
    }

    private func triggerSleepNow() {
        _ = runPmset(["sleepnow"])
    }

    @discardableResult
    private func runPmset(_ arguments: [String]) -> Bool {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = arguments
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            p.waitUntilExit()
            return p.terminationStatus == 0
        } catch {
            log("pmset \(arguments.joined(separator: " ")) error: \(error)")
            return false
        }
    }

    private func releaseLocked(fans: Int) {
        if let modeTemplate {
            for i in 0..<fans { _ = smc.write(String(format: modeTemplate, i), [0]) }
        } else if hasForceMask {
            _ = smc.write("FS! ", [0, 0])
        }
        if hasUnlock { _ = smc.write("Ftst", [0]) }
        holding = false
        lastLockedFanCount = nil
    }

    func releaseAll() {
        hwQueue.sync {
            let count = Int(smc.readUInt8("FNum") ?? 0)
            if count > 0 { releaseLocked(fans: count) }
            policy = FanPolicy.State()
            clamshellState = ClamshellPolicy.State()
            let applied = applySleepDisabledLocked(false, current: true, force: true)
            stateLock.lock()
            desiredRequest = .system
            confirmedRequest = .system
            applyPhase = .idle
            takeoverStartedAt = nil
            requestGeneration &+= 1
            scheduledRetryGeneration = nil
            clamshellConfig.enabled = false
            sleepDisabledApplied = applied
            stateLock.unlock()
        }
    }
}

let daemon = FanDaemon(smc: smc)

// MARK: Exit → always hand fans back

let signalQueue = DispatchQueue(label: "signals")
var signalSources: [DispatchSourceSignal] = []
for sig in [SIGTERM, SIGINT, SIGHUP] {
    signal(sig, SIG_IGN)
    let src = DispatchSource.makeSignalSource(signal: sig, queue: signalQueue)
    src.setEventHandler {
        daemon.releaseAll()
        unlink(FanProtocol.socketPath)
        log("stopped — fans back to macOS")
        exit(0)
    }
    src.resume()
    signalSources.append(src)
}
// Sleep resets the unlock flag in firmware; the 1 s loop simply re-applies on wake.
daemon.releaseAll()

// MARK: Socket

unlink(FanProtocol.socketPath)
let fd = socket(AF_UNIX, SOCK_STREAM, 0)
guard fd >= 0 else { log("socket() failed: \(errno)"); exit(1) }
var addr = sockaddr_un()
addr.sun_family = sa_family_t(AF_UNIX)
let pathBytes = Array(FanProtocol.socketPath.utf8)
withUnsafeMutableBytes(of: &addr.sun_path) { buf in
    for (i, b) in pathBytes.prefix(buf.count - 1).enumerated() { buf[i] = b }
}
let bound = withUnsafePointer(to: &addr) {
    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
}
guard bound == 0, chown(FanProtocol.socketPath, ownerUID, 0) == 0, chmod(FanProtocol.socketPath, 0o600) == 0,
      listen(fd, 8) == 0 else {
    log("socket setup failed: \(errno)")
    exit(1)
}
log("listening on \(FanProtocol.socketPath) for uid \(ownerUID)")

let timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "tick"))
timer.schedule(deadline: .now() + 1, repeating: 1)
timer.setEventHandler { daemon.tick() }
timer.resume()

func serve(_ client: Int32) {
    defer { close(client) }
    var tv = timeval(tv_sec: 2, tv_usec: 0)
    setsockopt(client, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
    var on: Int32 = 1
    setsockopt(client, SOL_SOCKET, SO_NOSIGPIPE, &on, socklen_t(MemoryLayout<Int32>.size))
    // Socket is 0600 + owned by the user, but check the peer anyway.
    var peerUID: uid_t = 0, peerGID: gid_t = 0
    guard getpeereid(client, &peerUID, &peerGID) == 0, peerUID == ownerUID || peerUID == 0 else { return }
    var buf = [UInt8](repeating: 0, count: FanProtocol.maxLineBytes)
    let n = buf.withUnsafeMutableBytes { read(client, $0.baseAddress, $0.count) }
    guard n > 0, n < FanProtocol.maxLineBytes else { return }
    let reply: FanProtocol.Reply
    if let cmd = FanProtocol.decode(String(decoding: buf.prefix(n), as: UTF8.self)) {
        reply = daemon.handle(cmd)
    } else {
        reply = FanProtocol.Reply(ok: false, error: "bad request", request: .system, overheating: false, unsupported: false)
    }
    var data = (try? JSONEncoder().encode(reply)) ?? Data()
    data.append(0x0A)
    _ = data.withUnsafeBytes { write(client, $0.baseAddress, $0.count) }
}

while true {
    let client = accept(fd, nil, nil)
    if client < 0 { continue }
    DispatchQueue.global().async { serve(client) }
}
