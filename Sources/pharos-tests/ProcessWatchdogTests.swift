import Foundation
import PharosCore

func testProcessWatchdog() {
    let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    // 1. Alert-only mode raises tiered memory alerts (16G -> 32G) and never emits killTargets.
    var wd = ProcessWatchdog()
    var cfg = WatchdogRuleConfig(
        autoKillEnabled: false,
        scope: .scriptsOnly,
        autoKillOnMemory: true,
        memoryTriggerGB: 24,
        autoKillOnCPU: true,
        cpuTriggerPercent: 95,
        sustainedTicksRequired: 3,
        alertOnMemory: true,
        alertMemoryGB: 16,
        alertOnCPU: true,
        alertCPUPercent: 200
    )

    let py18G = ProcessSnapshot(
        pid: 2796,
        ppid: 2792,
        name: "Python",
        executablePath: "/opt/homebrew/Cellar/python@3.13/3.13.3_1/Frameworks/Python.framework/Versions/3.13/Resources/Python.app/Contents/MacOS/Python",
        arguments: ["Python", "-"],
        memoryBytes: 18 * 1024 * 1024 * 1024,
        ports: [],
        startTime: t0,
        cpuPercent: 32.0
    )

    let e1 = wd.evaluate(processes: [py18G], cpuPercentByPID: [:], config: cfg)
    expectEq(e1.alerts.count, 1, "crosses 16G threshold -> raises 1st overload alert")
    expectEq(e1.killTargets.count, 0, "autoKill disabled -> 0 killTargets")

    // Staying at 18G does not spam alerts
    let e2 = wd.evaluate(processes: [py18G], cpuPercentByPID: [:], config: cfg)
    expectEq(e2.alerts.count, 0, "same 16G band does not repeat alert")

    // Escalating to 34G triggers tiered re-alert (32G step)
    let py34G = ProcessSnapshot(
        pid: 2796,
        ppid: 2792,
        name: "Python",
        executablePath: py18G.executablePath,
        arguments: ["Python", "-"],
        memoryBytes: 34 * 1024 * 1024 * 1024,
        ports: [],
        startTime: t0,
        cpuPercent: 32.0
    )
    let e3 = wd.evaluate(processes: [py34G], cpuPercentByPID: [:], config: cfg)
    expectEq(e3.alerts.count, 1, "escalating past 32G triggers stepped re-alert")

    // 2. Protected process safeguards in Auto-Kill mode
    cfg.autoKillEnabled = true
    let protectedList = [
        ProcessSnapshot(pid: 88, ppid: 1, name: "WindowServer", memoryBytes: 40 * 1024 * 1024 * 1024, cpuPercent: 120.0),
        ProcessSnapshot(pid: 300, ppid: 1, name: "mysqld", memoryBytes: 40 * 1024 * 1024 * 1024, ports: [ListeningPort(port: 3306, loopbackOnly: true)], cpuPercent: 120.0),
        ProcessSnapshot(pid: 301, ppid: 1, name: "grok", executablePath: "/opt/homebrew/bin/grok", memoryBytes: 40 * 1024 * 1024 * 1024, cpuPercent: 120.0),
        ProcessSnapshot(pid: 302, ppid: 1, name: "Google Chrome", executablePath: "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", memoryBytes: 40 * 1024 * 1024 * 1024, cpuPercent: 120.0),
        // Listening Python dev server (port 4770) must remain safe under .scriptsOnly
        ProcessSnapshot(pid: 303, ppid: 1, name: "Python", executablePath: py18G.executablePath, arguments: ["Python", "server.py", "--port", "4770"], memoryBytes: 40 * 1024 * 1024 * 1024, ports: [ListeningPort(port: 4770, loopbackOnly: true)], cpuPercent: 120.0),
    ]
    var safeWd = ProcessWatchdog()
    for _ in 0..<4 {
        let res = safeWd.evaluate(processes: protectedList, cpuPercentByPID: [:], config: cfg, selfPID: 99999)
        expectEq(res.killTargets.count, 0, "protected apps, hosts, DBs, and listening scripts never auto-killed")
    }

    // 3. Runaway un-ported script triggers auto-kill strictly after `sustainedTicksRequired` (3 ticks)
    let runaway = ProcessSnapshot(
        pid: 5357,
        ppid: 5353,
        name: "Python",
        executablePath: py18G.executablePath,
        arguments: ["Python", "-"],
        memoryBytes: 26 * 1024 * 1024 * 1024,
        ports: [],
        startTime: t0,
        cpuPercent: 99.0
    )
    var killWd = ProcessWatchdog()
    expectEq(killWd.evaluate(processes: [runaway], cpuPercentByPID: [:], config: cfg, selfPID: 99999).killTargets.count, 0, "tick 1 < 3 required")
    expectEq(killWd.evaluate(processes: [runaway], cpuPercentByPID: [:], config: cfg, selfPID: 99999).killTargets.count, 0, "tick 2 < 3 required")
    let tick3 = killWd.evaluate(processes: [runaway], cpuPercentByPID: [:], config: cfg, selfPID: 99999)
    expectEq(tick3.killTargets.count, 1, "tick 3 hits sustained limit -> killTarget emitted")
    expectEq(tick3.killTargets.first?.pid, 5357, "correct PID targeted")
    expectEq(tick3.killTargets.first?.reason, .both, "both CPU & memory limits breached")

    // 4. PID reuse (different startTime) resets strike counter instead of inheriting old strikes
    let reusedPID = ProcessSnapshot(
        pid: 5357,
        ppid: 5353,
        name: "Python",
        executablePath: py18G.executablePath,
        arguments: ["Python", "new.py"],
        memoryBytes: 26 * 1024 * 1024 * 1024,
        ports: [],
        startTime: t0.addingTimeInterval(60),
        cpuPercent: 99.0
    )
    expectEq(killWd.evaluate(processes: [reusedPID], cpuPercentByPID: [:], config: cfg, selfPID: 99999).killTargets.count, 0, "PID reuse resets strike counter to 1")

    // 5. CPU notification noise reduction:
    // - Short-lived 14MB Python at 99% CPU (cool machine, attached to terminal) must NOT pop a CPU alert
    // - `swift-frontend` / `grep` must NOT pop CPU alerts
    // - Detached orphan Python running >= 2m and sustained >= 60s at >= 95% DOES alert
    var noiseWd = ProcessWatchdog()
    let alertOnlyCfg = WatchdogRuleConfig(autoKillEnabled: false, alertOnMemory: true, alertMemoryGB: 16, alertOnCPU: true, alertCPUPercent: 200)
    let now0 = t0.addingTimeInterval(300) // +5m
    let shortPy = ProcessSnapshot(pid: 8101, ppid: 8000, name: "Python", memoryBytes: 14 * 1024 * 1024, startTime: now0.addingTimeInterval(-15), cpuPercent: 99.0)
    let compiler = ProcessSnapshot(pid: 8102, ppid: 8000, name: "swift-frontend", memoryBytes: 500 * 1024 * 1024, startTime: now0.addingTimeInterval(-300), cpuPercent: 320.0)
    let grepProc = ProcessSnapshot(pid: 8103, ppid: 8000, name: "grep", memoryBytes: 5 * 1024 * 1024, startTime: now0.addingTimeInterval(-300), cpuPercent: 220.0)
    let attachedPyLong = ProcessSnapshot(pid: 8104, ppid: 8000, name: "Python", memoryBytes: 14 * 1024 * 1024, startTime: now0.addingTimeInterval(-300), cpuPercent: 99.0)

    let n1 = noiseWd.evaluate(processes: [shortPy, compiler, grepProc, attachedPyLong], cpuPercentByPID: [:], config: alertOnlyCfg, chipTemperature: 62.0, now: now0, selfPID: 99999)
    let n2 = noiseWd.evaluate(processes: [shortPy, compiler, grepProc, attachedPyLong], cpuPercentByPID: [:], config: alertOnlyCfg, chipTemperature: 62.0, now: now0.addingTimeInterval(75), selfPID: 99999)
    expectEq(n1.alerts.count, 0, "short tasks, compilers, grep, and cool 1-core attached python produce zero CPU alert noise")
    expectEq(n2.alerts.count, 0, "still zero CPU noise after 75s for 14MB attached python / compiler / grep")

    // Long-running (>= 2m) detached orphan Python sustained >= 60s at 99% DOES raise 1 alert
    let orphanLongPy = ProcessSnapshot(pid: 8105, ppid: 1, name: "Python", memoryBytes: 14 * 1024 * 1024, startTime: now0.addingTimeInterval(-200), cpuPercent: 99.0)
    let o1 = noiseWd.evaluate(processes: [orphanLongPy], cpuPercentByPID: [:], config: alertOnlyCfg, chipTemperature: 62.0, now: now0, selfPID: 99999)
    expectEq(o1.alerts.count, 0, "first breach waits 60s sustained confirmation")
    let o2 = noiseWd.evaluate(processes: [orphanLongPy], cpuPercentByPID: [:], config: alertOnlyCfg, chipTemperature: 62.0, now: now0.addingTimeInterval(65), selfPID: 99999)
    expectEq(o2.alerts.count, 1, "orphan script running >2m & sustained >60s alerts cleanly")

    // Legacy JSON compatibility check (`alertEnabled` without `alertOnMemory` / `alertOnCPU`)
    let legacyData = Data(#"{"autoKillEnabled":false,"scope":"scriptsOnly","autoKillOnMemory":true,"memoryTriggerGB":24,"autoKillOnCPU":true,"cpuTriggerPercent":95,"sustainedTicksRequired":3,"alertEnabled":false,"alertMemoryGB":16}"#.utf8)
    let decodedLegacy = try? JSONDecoder().decode(WatchdogRuleConfig.self, from: legacyData)
    expectEq(decodedLegacy?.alertOnMemory, false, "legacy alertEnabled migrates to alertOnMemory")
    expectEq(decodedLegacy?.alertOnCPU, false, "legacy alertEnabled migrates to alertOnCPU")
}
