import Foundation
import PharosCore

func testCPUDoctorNominal() {
    let procs = [
        ProcessSnapshot(pid: 200, ppid: 100, name: "TextEdit", memoryBytes: 50 * 1024 * 1024, cpuTimeNs: 10_000_000, cpuPercent: 0.5),
        ProcessSnapshot(pid: 201, ppid: 100, name: "Calculator", memoryBytes: 30 * 1024 * 1024, cpuTimeNs: 5_000_000, cpuPercent: 0.1)
    ]

    let report = CPUDoctor.diagnose(processes: procs, chipTemperature: 50.0)

    expectEq(report.isNominal, true, "nominal state when cpu load is low")
    expectEq(report.processes.isEmpty, true, "no culprits in nominal state")
}

func testCPUDoctorPortImmunity() {
    // Legitimate local API projects (e.g. minimax2api, uvicorn, next dev) with ppid == 1, listening on ports
    let procs = [
        ProcessSnapshot(
            pid: 4555,
            ppid: 1, // orphaned / background launch
            name: "python3",
            executablePath: "/opt/homebrew/bin/python3",
            cwd: "/Users/dev/minimax2api",
            arguments: ["python3", "main.py"],
            memoryBytes: 109 * 1024 * 1024,
            ports: [ListeningPort(port: 4555, loopbackOnly: false)],
            cpuTimeNs: 50_000_000,
            cpuPercent: 0.2
        ),
        ProcessSnapshot(
            pid: 4790,
            ppid: 1,
            name: "node",
            executablePath: "/opt/homebrew/bin/node",
            cwd: "/Users/dev/lobehub2api",
            arguments: ["node", "dist/index.js"],
            memoryBytes: 60 * 1024 * 1024,
            ports: [ListeningPort(port: 4790, loopbackOnly: true)],
            cpuTimeNs: 30_000_000,
            cpuPercent: 0.0
        ),
        ProcessSnapshot(
            pid: 3306,
            ppid: 1,
            name: "mysqld",
            executablePath: "/opt/homebrew/bin/mysqld",
            memoryBytes: 534 * 1024 * 1024,
            ports: [ListeningPort(port: 3306, loopbackOnly: true)],
            cpuTimeNs: 80_000_000,
            cpuPercent: 0.1
        )
    ]

    let report = CPUDoctor.diagnose(processes: procs, chipTemperature: 55.0)

    expectEq(report.isNominal, true, "listening API projects are immune from runaway heat diagnosis")
    expectEq(report.processes.isEmpty, true, "0 false positives for active listening services")
}

func testCPUDoctorHighCPURunaway() {
    let procs = [
        ProcessSnapshot(
            pid: 5001,
            ppid: 100,
            name: "stress",
            executablePath: "/usr/local/bin/stress",
            arguments: ["stress", "--cpu", "4"],
            memoryBytes: 120 * 1024 * 1024,
            cpuTimeNs: 50_000_000_000,
            cpuPercent: 99.0
        )
    ]

    let report = CPUDoctor.diagnose(processes: procs, chipTemperature: 85.0)

    expectEq(report.isNominal, false, "not nominal when high CPU process exists")
    expectEq(report.processes.count, 1, "found 1 runaway process")
    let p = report.processes.first!
    expectEq(p.pid, 5001, "pid matches")
    expectEq(p.name, "stress", "name matches")
    expectEq(p.cpuPercent, 99.0, "cpu% matches")
    expectEq(p.category, CPUCulpritCategory.highWorkload, "categorized as highWorkload")
}

func testCPUDoctorOrphanScript() {
    let procs = [
        ProcessSnapshot(
            pid: 6002,
            ppid: 1, // orphaned!
            name: "python3",
            executablePath: "/opt/homebrew/bin/python3",
            cwd: "/Users/dev/train",
            arguments: ["python3", "worker.py", "--concurrency", "4"],
            memoryBytes: 350 * 1024 * 1024,
            ports: [], // No ports!
            cpuTimeNs: 12_000_000_000,
            cpuPercent: 85.0 // Substantial runaway CPU!
        )
    ]

    let report = CPUDoctor.diagnose(processes: procs, chipTemperature: 65.0)

    expectEq(report.processes.count, 1, "found orphaned python worker")
    let p = report.processes.first!
    expectEq(p.pid, 6002, "pid matches")
    expectEq(p.isOrphan, true, "isOrphan is true")
    expectEq(p.category, CPUCulpritCategory.runawayOrphan, "categorized as runawayOrphan")
    expect(p.fullCommand.contains("worker.py"), "fullCommand contains args")
    expectEq(p.workingDirectory, "/Users/dev/train", "cwd matches")
}

func testCPUDoctorSafeExclusions() {
    let procs = [
        ProcessSnapshot(pid: 1, ppid: 0, name: "launchd", memoryBytes: 10 * 1024 * 1024, cpuPercent: 80.0),
        ProcessSnapshot(pid: 88, ppid: 1, name: "WindowServer", memoryBytes: 200 * 1024 * 1024, cpuPercent: 95.0),
        ProcessSnapshot(pid: getpid(), ppid: 1, name: "Pharos", memoryBytes: 50 * 1024 * 1024, cpuPercent: 85.0)
    ]

    let report = CPUDoctor.diagnose(processes: procs, chipTemperature: 90.0)

    expectEq(report.isNominal, true, "system critical processes and self are safely excluded")
    expectEq(report.processes.isEmpty, true, "no culprits returned for excluded processes")
}

func testCPURateTrackerDifferential() {
    let tracker = CPURateTracker()
    let t0 = Date(timeIntervalSince1970: 1000.0)
    let t1 = Date(timeIntervalSince1970: 1001.0) // +1.0s

    // First sample establishes baseline
    let r0 = tracker.sample(pid: 999, cpuTimeNs: 1_000_000_000, startTime: t0, now: t0)
    expect(r0 >= 0, "first sample non-negative")

    // Second sample at +1s with +0.8s CPU burned -> instant 80% (smoothed ~52-80%)
    let r1 = tracker.sample(pid: 999, cpuTimeNs: 1_800_000_000, startTime: t0, now: t1)
    expect(r1 > 40.0, "differential rate calculation captures active load")

    // Re-evaluating with same timestamp or dt < 0.2s must preserve r1 (never reset to 0%)
    let rSame = tracker.sample(pid: 999, cpuTimeNs: 1_800_000_000, startTime: t0, now: t1)
    expectEq(rSame, r1, "same scan timestamp preserves smoothed CPU%")
    let rShort = tracker.sample(pid: 999, cpuTimeNs: 1_800_000_000, startTime: t0, now: t1.addingTimeInterval(0.1))
    expectEq(rShort, r1, "sub-200ms re-evaluation preserves smoothed CPU%")
}

func testCPUDoctorMachTimebaseAndShellOrphanChain() {
    // 1. Mach timebase conversion: Apple Silicon (125/3 ns/tick -> 24M ticks = 1.0s)
    expectEq(ProcessScanner.ticksToNanoseconds(24_000_000, numer: 125, denom: 3), 1_000_000_000, "Apple Silicon Mach ticks convert to exact ns")
    expectEq(ProcessScanner.ticksToNanoseconds(1_000_000_000, numer: 1, denom: 1), 1_000_000_000, "1:1 Intel Mach ticks unchanged")

    // 2. Detached shell wrapper (`launchd(1) -> zsh(7000) -> Python(7001)`) caught as orphan even at 55% CPU
    let detachedShell = ProcessSnapshot(pid: 7000, ppid: 1, name: "zsh", memoryBytes: 1_024 * 1024, cpuPercent: 0.0)
    let agentPython = ProcessSnapshot(
        pid: 7001,
        ppid: 7000,
        name: "Python",
        arguments: ["Python", "tools/build_ecard_sm.py"],
        memoryBytes: 6 * 1024 * 1024,
        ports: [],
        cpuPercent: 55.0
    )
    let orphanReport = CPUDoctor.diagnose(processes: [detachedShell, agentPython], chipTemperature: 55.0)
    expectEq(orphanReport.processes.count, 1, "agent python under detached zsh caught as orphan")
    expectEq(orphanReport.processes.first?.isOrphan, true, "detached shell child marked isOrphan")
    expectEq(orphanReport.processes.first?.category, .runawayOrphan, "detached shell child categorized as runawayOrphan")

    // 3. Live interactive Terminal / IDE shell (`App(8000, ppid 1) -> zsh(8001, ppid 8000) -> Python(8002, ppid 8001)`)
    // must NOT be falsely flagged as an orphan at 55% CPU (< highCpuThreshold 70%).
    let ideApp = ProcessSnapshot(pid: 8000, ppid: 1, name: "Antigravity", memoryBytes: 100 * 1024 * 1024, cpuPercent: 1.0)
    let liveShell = ProcessSnapshot(pid: 8001, ppid: 8000, name: "zsh", memoryBytes: 2 * 1024 * 1024, cpuPercent: 0.0)
    let interactivePython = ProcessSnapshot(pid: 8002, ppid: 8001, name: "Python", memoryBytes: 10 * 1024 * 1024, ports: [], cpuPercent: 55.0)
    let liveReport = CPUDoctor.diagnose(processes: [ideApp, liveShell, interactivePython], chipTemperature: 55.0)
    expectEq(liveReport.isNominal, true, "interactive shell under live IDE app not flagged as orphan")

    // 4. Unified CPU + Memory diagnostics: catches 119G memory hog even at moderate 30% CPU,
    // and combined 99% CPU + 20G overload as `.combinedOverload`.
    let memHog = ProcessSnapshot(
        pid: 9001,
        ppid: 9000,
        name: "Python",
        executablePath: "/opt/homebrew/Cellar/python@3.13/Resources/Python.app/Contents/MacOS/Python",
        arguments: ["Python", "-"],
        memoryBytes: 120 * 1024 * 1024 * 1024,
        ports: [],
        cpuPercent: 30.0
    )
    let combo = ProcessSnapshot(
        pid: 9002,
        ppid: 9000,
        name: "node",
        arguments: ["node", "worker.js"],
        memoryBytes: 20 * 1024 * 1024 * 1024,
        ports: [],
        cpuPercent: 98.0
    )
    let memReport = CPUDoctor.diagnose(processes: [memHog, combo], chipTemperature: 60.0)
    expectEq(memReport.processes.count, 2, "unified report detects both memoryHog and combinedOverload")
    expectEq(memReport.processes.first?.pid, 9001, "120G memory hog ranks first")
    expectEq(memReport.processes.first?.category, .memoryHog, "120G moderate-CPU task classified as memoryHog")
    expectEq(memReport.processes.last?.category, .combinedOverload, "98% CPU + 20G RAM classified as combinedOverload")
}

func testCPUDoctorDurationFormatting() {
    expectEq(CPUDoctor.formatDuration(45), "45s", "under 1m formatted as seconds")
    expectEq(CPUDoctor.formatDuration(125), "2m 5s", "minutes and seconds")
    expectEq(CPUDoctor.formatDuration(3665), "1h 1m", "hours and minutes")
}
