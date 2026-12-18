import Foundation
import PharosCore

func testCLIInstallPolicy() {
    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("pharos-cli-install-test-\(UUID().uuidString)").path
    let appExe = root + "/Applications/Pharos.app/Contents/MacOS/Pharos"
    let plistDir = root + "/Applications/Pharos.app/Contents"
    let brewBin = root + "/opt/homebrew/bin"
    let localBin = root + "/usr/local/bin"
    defer {
        // Restore permissions before cleanup in case a test made a temp bin read-only.
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: brewBin)
        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: localBin)
        try? fm.removeItem(atPath: root)
    }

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

    // 0. Architecture-specific candidate directory order.
    expectEq(
        CLIInstallPolicy.defaultCandidateDirectories(for: .appleSilicon),
        ["/opt/homebrew/bin", "/usr/local/bin"],
        "Apple Silicon prefers /opt/homebrew/bin then /usr/local/bin"
    )
    expectEq(
        CLIInstallPolicy.defaultCandidateDirectories(for: .intel),
        ["/usr/local/bin"],
        "Intel targets /usr/local/bin only"
    )

    // 0b. Permanent app bundle path guards (never symlink DMG, AppTranslocation, Downloads, or .build).
    expect(CLIInstallPolicy.isPermanentAppBundlePath("/Applications/Pharos.app", homeDirectory: "/Users/tester"), "/Applications/Pharos.app is permanent")
    expect(CLIInstallPolicy.isPermanentAppBundlePath("/Users/tester/Applications/Pharos.app", homeDirectory: "/Users/tester"), "~/Applications/Pharos.app is permanent")
    expect(!CLIInstallPolicy.isPermanentAppBundlePath("/Volumes/Pharos/Pharos.app", homeDirectory: "/Users/tester"), "mounted DMG is rejected")
    expect(!CLIInstallPolicy.isPermanentAppBundlePath("/private/var/folders/aa/bb/T/AppTranslocation/1234/d/Pharos.app", homeDirectory: "/Users/tester"), "AppTranslocation is rejected")
    expect(!CLIInstallPolicy.isPermanentAppBundlePath("/Users/tester/Downloads/Pharos.app", homeDirectory: "/Users/tester"), "Downloads is rejected")
    expect(!CLIInstallPolicy.isPermanentAppBundlePath("/Users/tester/repo/.build/debug/Pharos", homeDirectory: "/Users/tester"), ".build dev binary is rejected")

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
    let autoRepairDangling = CLIInstallPolicy.autoInstallDecision(
        bundlePath: "/Applications/Pharos.app",
        executablePath: appExe,
        userOptedOut: false,
        candidateDirectories: candidates,
        fileManager: fm
    )
    expectEq(
        autoRepairDangling,
        .installSilently(CLIInstallPlan(
            linkPath: WorkspaceMatcher.normalize(staleLink),
            targetPath: CLIInstallPolicy.resolvePath(appExe),
            requiresAdmin: false
        )),
        "auto-install silently repairs dangling pharos symlink"
    )
    if let repairPlan = CLIInstallPolicy.installPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm) {
        try? CLIInstallPolicy.installDirectly(repairPlan, fileManager: fm)
    }
    expectEq(
        CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm).isInstalled,
        true,
        "repair replaces stale symlink"
    )

    // 5b. Auto-install sees alreadyInstalled when symlink is valid.
    expectEq(
        CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        ),
        .alreadyInstalled(linkPath: WorkspaceMatcher.normalize(staleLink)),
        "auto-install returns alreadyInstalled when valid symlink exists"
    )

    // 5c. User opt-out & non-permanent bundle guard.
    try? fm.removeItem(atPath: staleLink)
    expectEq(
        CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: true,
            candidateDirectories: candidates,
            fileManager: fm
        ),
        .skip(.userOptedOut),
        "auto-install respects user opt-out after manual uninstall"
    )
    expectEq(
        CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Volumes/Pharos/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        ),
        .skip(.notPermanentAppBundle),
        "auto-install skips when running inside mounted DMG"
    )

    // 5d. Intel scenario: single /usr/local/bin candidate installs silently when writable.
    let intelDecisionWritable = CLIInstallPolicy.autoInstallDecision(
        bundlePath: "/Applications/Pharos.app",
        executablePath: appExe,
        userOptedOut: false,
        candidateDirectories: [localBin],
        fileManager: fm
    )
    expectEq(
        intelDecisionWritable,
        .installSilently(CLIInstallPlan(
            linkPath: WorkspaceMatcher.normalize(localBin) + "/pharos",
            targetPath: CLIInstallPolicy.resolvePath(appExe),
            requiresAdmin: false
        )),
        "Intel auto-installs silently into writable /usr/local/bin"
    )

    // 5e. Read-only directories (fresh Mac without Homebrew): returns .needsAdminOffer pointing to /usr/local/bin.
    try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: brewBin)
    try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: localBin)
    if !fm.isWritableFile(atPath: localBin) {
        let appleReadOnly = CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        )
        expectEq(
            appleReadOnly,
            .needsAdminOffer(CLIInstallPlan(
                linkPath: WorkspaceMatcher.normalize(localBin) + "/pharos",
                targetPath: CLIInstallPolicy.resolvePath(appExe),
                requiresAdmin: true
            )),
            "read-only bins offer admin install targeting /usr/local/bin (in macOS /etc/paths)"
        )

        let intelReadOnly = CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: [localBin],
            fileManager: fm
        )
        expectEq(
            intelReadOnly,
            .needsAdminOffer(CLIInstallPlan(
                linkPath: WorkspaceMatcher.normalize(localBin) + "/pharos",
                targetPath: CLIInstallPolicy.resolvePath(appExe),
                requiresAdmin: true
            )),
            "Intel read-only /usr/local/bin offers one-time admin install"
        )
    }
    try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: brewBin)
    try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: localBin)

    // 5f. Stale Pharos symlink in non-writable /usr/local/bin while /opt/homebrew/bin is writable (Apple Silicon migration).
    let staleLocal = localBin + "/pharos"
    try? fm.createSymbolicLink(atPath: staleLocal, withDestinationPath: "/Applications/OldPharos.app/Contents/MacOS/Pharos")
    try? fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: localBin)
    if !fm.isWritableFile(atPath: localBin) {
        let migrationDecision = CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        )
        expectEq(
            migrationDecision,
            .installSilently(CLIInstallPlan(
                linkPath: WorkspaceMatcher.normalize(brewBin) + "/pharos",
                targetPath: CLIInstallPolicy.resolvePath(appExe),
                requiresAdmin: false
            )),
            "falls back silently to higher-priority writable /opt/homebrew/bin when stale /usr/local/bin link is root-owned"
        )
    }
    try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: localBin)
    try? fm.removeItem(atPath: staleLocal)

    // 5g. Live foreign symlink pointing to an unrelated binary is never hijacked by auto-install.
    let foreignBin = root + "/other-tool/bin/pharos"
    try? fm.createDirectory(atPath: (foreignBin as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
    fm.createFile(atPath: foreignBin, contents: Data("#!/bin/sh\necho foreign\n".utf8))
    try? fm.createSymbolicLink(atPath: staleLink, withDestinationPath: foreignBin)
    expectEq(
        CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        ),
        .skip(.foreignSymlink(linkPath: WorkspaceMatcher.normalize(staleLink), currentTarget: foreignBin)),
        "auto-install never overwrites live symlink belonging to an unrelated tool"
    )

    // 6. Regular file conflict blocks installPlan, uninstallPlan, and autoInstallDecision safely.
    try? fm.removeItem(atPath: staleLink)
    fm.createFile(atPath: staleLink, contents: Data("other binary".utf8))
    expectEq(
        CLIInstallPolicy.inspect(executablePath: appExe, candidateDirectories: candidates, fileManager: fm),
        .conflictFile(path: WorkspaceMatcher.normalize(staleLink)),
        "detects non-symlink regular file conflict"
    )
    expectEq(
        CLIInstallPolicy.autoInstallDecision(
            bundlePath: "/Applications/Pharos.app",
            executablePath: appExe,
            userOptedOut: false,
            candidateDirectories: candidates,
            fileManager: fm
        ),
        .skip(.conflictFile(path: WorkspaceMatcher.normalize(staleLink))),
        "auto-install skips regular file conflict"
    )
    expectEq(CLIInstallPolicy.installPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm), nil, "never overwrites regular file")
    expectEq(CLIInstallPolicy.uninstallPlan(executablePath: appExe, candidateDirectories: candidates, fileManager: fm), nil, "never deletes regular file")
}
