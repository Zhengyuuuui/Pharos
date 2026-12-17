import Foundation
import PharosCore

func testCLIInstallPolicy() {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("pharos-cli-install-test-\(UUID().uuidString)").path
    let appExe = root + "/Applications/Pharos.app/Contents/MacOS/Pharos"
    let plistDir = root + "/Applications/Pharos.app/Contents"
    let brewBin = root + "/opt/homebrew/bin"
    let localBin = root + "/usr/local/bin"
    defer { try? fm.removeItem(atPath: root) }

    try? fm.createDirectory(atPath: (appExe as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    try? fm.createDirectory(atPath: brewBin, withIntermediateDirectories: true)
    try? fm.createDirectory(atPath: localBin, withIntermediateDirectories: true)
    fm.createFile(atPath: appExe, contents: Data("#!/bin/sh\necho ok\n".utf8))

    let plistXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict>
        <key>CFBundleShortVersionString</key><string>3.4.0</string>
    </dict></plist>
    """
    fm.createFile(atPath: plistDir + "/Info.plist", contents: Data(plistXML.utf8))

    let candidates = [brewBin, localBin]

    // 1. Not installed selects first writable directory with requiresAdmin = false.
    let initial = CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm)
    expectEq(
        initial,
        .notInstalled(preferredLinkPath: WorkspaceMatcher.normalize(brewBin) + "/pharos", requiresAdmin: false),
        "selects first writable bin directory"
    )

    // 2. Direct install creates symlink and inspect returns .installed.
    let plan = CLIInstallPolicy.installPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm)
    expect(plan != nil, "installPlan succeeds")
    expectEq(plan?.requiresAdmin, false, "temp writable dir needs no admin")
    if let plan {
        try? CLIInstallPolicy.installDirectly(plan, fileManager: fm)
    }
    let afterInstall = CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm)
    expectEq(
        afterInstall,
        .installed(linkPath: WorkspaceMatcher.normalize(brewBin) + "/pharos", targetPath: CLIInstallPolicy.resolvePath(appExe)),
        "inspect detects valid installed symlink"
    )

    // 3. Version lookup resolves Info.plist cleanly through symlink (and bare PATH command fallback).
    let version = CLIInstallPolicy.resolveBundleVersion(executableArgument: brewBin + "/pharos")
    expectEq(version, "3.4.0", "resolveBundleVersion finds Info.plist through symlink")
    let bareVersion = CLIInstallPolicy.resolveBundleVersion(executableArgument: "pharos")
    expectEq(bareVersion, CLIInstallPolicy.resolveBundleVersion(executableArgument: nil), "bare command name falls back cleanly without breaking")

    // 4. Uninstall cleanly removes Pharos symlink without touching target executable.
    let uninstall = CLIInstallPolicy.uninstallPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm)
    expect(uninstall != nil, "uninstallPlan detects valid symlink")
    if let uninstall {
        try? CLIInstallPolicy.uninstallDirectly(uninstall, fileManager: fm)
    }
    expect(fm.fileExists(atPath: appExe), "target binary preserved after symlink removal")
    expectEq(
        CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm),
        .notInstalled(preferredLinkPath: WorkspaceMatcher.normalize(brewBin) + "/pharos", requiresAdmin: false),
        "inspect returns .notInstalled after uninstall"
    )

    // 5. Existing symlink pointing elsewhere (or dangling) reports .pointingElsewhere and repairs cleanly.
    let staleLink = brewBin + "/pharos"
    try? fm.createSymbolicLink(atPath: staleLink, withDestinationPath: root + "/old/Pharos")
    let staleStatus = CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm)
    expectEq(
        staleStatus,
        .pointingElsewhere(linkPath: WorkspaceMatcher.normalize(staleLink), currentTarget: root + "/old/Pharos"),
        "detects stale/dangling symlink"
    )
    if let repairPlan = CLIInstallPolicy.installPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm) {
        try? CLIInstallPolicy.installDirectly(repairPlan, fileManager: fm)
    }
    expectEq(
        CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm).isInstalled,
        true,
        "repair replaces stale symlink"
    )

    // 6. Regular file conflict blocks installPlan and uninstallPlan safely.
    try? fm.removeItem(atPath: staleLink)
    fm.createFile(atPath: staleLink, contents: Data("other binary".utf8))
    expectEq(
        CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm),
        .conflictFile(path: WorkspaceMatcher.normalize(staleLink)),
        "detects non-symlink regular file conflict"
    )
    expectEq(CLIInstallPolicy.installPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm), nil, "never overwrites regular file")
    expectEq(CLIInstallPolicy.uninstallPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm), nil, "never deletes regular file")
}
