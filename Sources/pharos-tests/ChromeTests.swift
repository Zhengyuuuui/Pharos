import Foundation
import PharosCore

private let chrome = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
private let helper = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Framework.framework/Versions/1/Helpers/Google Chrome Helper (Renderer).app/Contents/MacOS/Google Chrome Helper (Renderer)"

func testChromeParse() {
    // Real command line from this machine (9367 debug profile behind a proxy).
    let c = ChromeInstances.parse([
        chrome, "--user-data-dir=/Users/me/chrome9367-clean", "--remote-debugging-port=9367",
        "--remote-allow-origins=http://localhost:9367,http://127.0.0.1:9367",
        "--proxy-server=http://127.0.0.1:7890", "--no-first-run", "--no-default-browser-check",
        "--enable-features=Foo,Bar", "https://account.minimax.io/unified-login",
    ])
    expectEq(c.userDataDir, "/Users/me/chrome9367-clean", "user-data-dir")
    expectEq(c.debugPort, 9367, "debug port")
    expectEq(c.proxyServer, "http://127.0.0.1:7890", "proxy")
    expectEq(c.startURL, "https://account.minimax.io/unified-login", "start URL")
    expectEq(c.extraFlags, ["--no-first-run", "--no-default-browser-check"],
             "extras kept; derived allow-origins and feature lists dropped")

    let quoted = ChromeInstances.parse([chrome, "--user-data-dir=\"/Users/me/my profile/\""])
    expectEq(quoted.userDataDir, "/Users/me/my profile", "quoted + trailing slash normalized")

    let normal = ChromeInstances.parse([chrome, "--new-window", "--restart", "--restore-last-session", "-psn_0_12345", "about:blank"])
    expect(normal.isDefaultProfile, "no user-data-dir → default profile")
    expectEq(normal.startURL, nil, "about:blank isn't a start URL")
    expectEq(normal.extraFlags, [], "transient launch/restart/PSN flags are ignored")
}

func testChromeLaunchArgsRoundTrip() {
    let c = ChromeConfig(userDataDir: "/Users/me/chrome-dig", debugPort: 9223,
                         proxyServer: "http://127.0.0.1:7890", startURL: "https://grok.com",
                         extraFlags: ["--no-first-run"])
    let args = ChromeInstances.launchArguments(c)
    expectEq(args, [
        "--user-data-dir=/Users/me/chrome-dig", "--remote-debugging-port=9223",
        "--remote-allow-origins=http://localhost:9223,http://127.0.0.1:9223",
        "--proxy-server=http://127.0.0.1:7890", "--no-first-run", "https://grok.com",
    ], "launch args, allow-origins regenerated for the port")
    expectEq(ChromeInstances.parse([chrome] + args), c, "parse(launchArguments(c)) == c")

    let plain = ChromeConfig()
    expectEq(ChromeInstances.launchArguments(plain), [], "default profile → no flags")
    let defaultDir = ChromeConfig(userDataDir: ChromeInstances.defaultUserDataDir)
    expectEq(ChromeInstances.launchArguments(defaultDir), [], "explicit default dir isn't passed")
}

func testChromiumBrowsers() {
    expectEq(ChromiumBrowser.identify(path: "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"), .edge, "Edge")
    expectEq(ChromiumBrowser.identify(path: "/Applications/Brave Browser.app/Contents/MacOS/Brave Browser"), .brave, "Brave")
    expectEq(ChromiumBrowser.identify(path: "/Applications/Google Chrome Canary.app/Contents/MacOS/Google Chrome Canary"),
             .chromeCanary, "Canary isn't mistaken for Chrome")
    expectEq(ChromiumBrowser.identify(path: "/Applications/Chromium.app/Contents/MacOS/Chromium"), .chromium, "Chromium")
    expectEq(ChromiumBrowser.identify(path: "/Applications/Microsoft Edge.app/Contents/Frameworks/x/Microsoft Edge Helper"),
             nil, "helpers aren't browsers")
    expectEq(ChromiumBrowser.identify(path: "/usr/bin/node"), nil, "unrelated")

    let edgeExe = "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge"
    let found = ChromeInstances.find(in: [
        ProcessSnapshot(pid: 10, ppid: 1, name: "Microsoft Edge", executablePath: edgeExe,
                        arguments: [edgeExe, "--user-data-dir=/Users/me/edge1", "--remote-debugging-port=9500"], memoryBytes: 5),
        ProcessSnapshot(pid: 11, ppid: 1, name: "Microsoft Edge", executablePath: edgeExe,
                        arguments: [edgeExe], memoryBytes: 5),
    ])
    expectEq(found.map(\.config.browser), [.edge, .edge], "running Edge instances detected")
    expectEq(found.first { $0.pid == 11 }?.config.profileKey, ChromiumBrowser.edge.defaultUserDataDir,
             "Edge default profile is Edge's own folder, not Chrome's")
    expectEq(ChromeInstances.shellCommand(ChromeConfig(browser: .brave, userDataDir: "/Users/me/b")),
             "open -na 'Brave Browser' --args --user-data-dir=/Users/me/b", "launch command uses the right app")

    // Presets saved before multi-browser support have no "browser" key.
    let old = Data(#"[{"id":"1","name":"grok","config":{"userDataDir":"/Users/me/x","debugPort":9223,"extraFlags":[]}}]"#.utf8)
    let decoded = try? JSONDecoder().decode([ChromePreset].self, from: old)
    expectEq(decoded?.first?.config.browser, .chrome, "old presets decode as Chrome")
    expectEq(decoded?.first?.config.debugPort, 9223, "old presets keep their fields")
}

func testChromeShellCommand() {
    let c = ChromeConfig(userDataDir: "/Users/me/chrome 9367", debugPort: 9367,
                         proxyServer: "http://127.0.0.1:7890", startURL: "https://x.com/?a=1&b=2",
                         extraFlags: ["--no-first-run"])
    expectEq(ChromeInstances.shellCommand(c),
             "open -na 'Google Chrome' --args '--user-data-dir=/Users/me/chrome 9367' --remote-debugging-port=9367 "
                + "--remote-allow-origins=http://localhost:9367,http://127.0.0.1:9367 "
                + "--proxy-server=http://127.0.0.1:7890 --no-first-run 'https://x.com/?a=1&b=2'",
             "shell command quotes spaces and & so it can be pasted into a terminal")
    expectEq(ChromeInstances.shellCommand(ChromeConfig()), "open -na 'Google Chrome'", "default profile → no --args")
}

func testChromeFindInstances() {
    let all = [
        ProcessSnapshot(pid: 100, ppid: 1, name: "Google Chrome", executablePath: chrome,
                        arguments: [chrome, "--new-window"], memoryBytes: 500),
        ProcessSnapshot(pid: 101, ppid: 100, name: "Google Chrome Helper (Renderer)", executablePath: helper,
                        arguments: [helper, "--type=renderer"], memoryBytes: 200),
        ProcessSnapshot(pid: 102, ppid: 101, name: "x", executablePath: helper, memoryBytes: 50),
        ProcessSnapshot(pid: 200, ppid: 1, name: "Google Chrome", executablePath: chrome,
                        arguments: [chrome, "--user-data-dir=/Users/me/chrome9366-clean",
                                    "--remote-debugging-port=9366"],
                        memoryBytes: 300, ports: [ListeningPort(port: 9366, loopbackOnly: true)]),
        ProcessSnapshot(pid: 201, ppid: 200, name: "h", executablePath: helper, memoryBytes: 30),
        // A renderer launched with the main executable path but --type= is a helper, not a browser.
        ProcessSnapshot(pid: 300, ppid: 200, name: "Google Chrome", executablePath: chrome,
                        arguments: [chrome, "--type=utility"], memoryBytes: 10),
        ProcessSnapshot(pid: 400, ppid: 1, name: "node", executablePath: "/opt/homebrew/bin/node", memoryBytes: 99),
        // Seen on this machine after a Chrome update: runs from a code-sign clone.
        ProcessSnapshot(pid: 500, ppid: 1, name: "Google Chrome",
                        executablePath: "/private/var/folders/f0/x/X/com.google.Chrome.code_sign_clone/code_sign_clone.HLHQXC/Google Chrome.app.bundle/Contents/MacOS/Google Chrome",
                        arguments: [chrome, "--user-data-dir=/Users/me/chrome9366-b", "--remote-debugging-port=9400"],
                        memoryBytes: 70),
    ]
    let found = ChromeInstances.find(in: all)
    expectEq(found.map(\.pid), [100, 200, 500], "browsers incl. code-sign clone, sorted by debug port")
    expectEq(found[0].memoryBytes, 750, "default instance memory includes nested helpers")
    expectEq(found[0].processCount, 3, "browser + 2 helpers")
    expectEq(found[1].memoryBytes, 340, "debug instance memory")
    expectEq(Set(found[1].allPIDs), Set<Int32>([200, 201, 300]), "helper tree PIDs")
    expectEq(found[1].id, "chrome:/Users/me/chrome9366-clean", "instance identity = browser + profile folder")
}

func testChromeLaunchProblems() {
    let running = ChromeInstances.find(in: [
        ProcessSnapshot(pid: 200, ppid: 1, name: "Google Chrome", executablePath: chrome,
                        arguments: [chrome, "--user-data-dir=/Users/me/a", "--remote-debugging-port=9366"],
                        memoryBytes: 1),
    ])
    let same = ChromeConfig(userDataDir: "/Users/me/a", debugPort: 9366)
    expectEq(ChromeInstances.problems(for: same, running: running, listeningPorts: [9366]), [.alreadyRunning],
             "same profile running → already running (its own port isn't a conflict)")

    let clash = ChromeConfig(userDataDir: "/Users/me/b", debugPort: 9366)
    expectEq(ChromeInstances.problems(for: clash, running: running, listeningPorts: [9366]), [.portInUse(9366)],
             "another instance holds the port")

    let dflt = ChromeConfig(debugPort: 9222)
    expectEq(ChromeInstances.problems(for: dflt, running: [], listeningPorts: []), [.defaultProfileWithDebugPort],
             "Chrome ignores debug port on the default profile")

    let ok = ChromeConfig(userDataDir: "/Users/me/c", debugPort: 9400)
    expectEq(ChromeInstances.problems(for: ok, running: running, listeningPorts: [9366]), [], "free → no problems")
}

func testChromeProfileHelpers() {
    let dir = NSTemporaryDirectory() + "pharos-chrome-\(UUID().uuidString)"
    try? FileManager.default.createDirectory(atPath: dir + "/Default", withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(atPath: dir) }
    let state = #"{"profile":{"info_cache":{"Default":{"name":"Work","user_name":"me@x.com"},"Profile 1":{"name":"Alt"}}}}"#
    FileManager.default.createFile(atPath: dir + "/Local State", contents: Data(state.utf8))
    FileManager.default.createFile(atPath: dir + "/Default/blob", contents: Data(repeating: 0, count: 10_000))

    expectEq(ChromeInstances.profileNames(in: dir), ["Work (me@x.com)", "Alt"], "profile names from Local State")
    expectEq(ChromeInstances.profileNames(in: dir + "/missing"), [], "missing Local State → empty")
    expect(ChromeInstances.folderSize(dir) >= 10_000, "folder size counts nested files")

    let preset = ChromePreset(name: "grok", config: ChromeConfig(userDataDir: dir, debugPort: 9223))
    let back = (try? JSONEncoder().encode([preset])).flatMap { try? JSONDecoder().decode([ChromePreset].self, from: $0) }
    expectEq(back, [preset], "presets round-trip through JSON")
}

func testChromeProxyStrategiesAndNodeSwitching() {
    var config = ChromeConfig(browser: .chrome, userDataDir: "/Users/me/chrome9222", debugPort: 9222)

    // 1. Follow System
    config.proxyStrategy = .followSystem
    expectEq(config.proxyStrategy, .followSystem, "default follow system")
    expect(!config.proxyStrategy.isDirect, "follow system is not direct")
    expectEq(config.proxyServer, nil, "follow system has no proxy server")
    expect(!config.extraFlags.contains("--no-proxy-server"), "no-proxy-server flag absent")

    // 2. Pure Direct
    config.proxyStrategy = .direct
    expect(config.proxyStrategy.isDirect, "direct is direct")
    expectEq(config.proxyServer, "direct://", "direct:// proxy server")
    expect(config.extraFlags.contains("--no-proxy-server"), "has --no-proxy-server flag")

    // 3. Clash Rule (7890)
    config.proxyStrategy = .clashMixedPort(7890)
    expectEq(config.proxyStrategy, .clashMixedPort(7890), "clash mixed port 7890")
    expect(!config.proxyStrategy.isDirect, "clash is not direct")
    expectEq(config.proxyServer, "http://127.0.0.1:7890", "clash proxy server")
    expect(!config.extraFlags.contains("--no-proxy-server"), "--no-proxy-server removed")

    // 4. Dedicated Node Selection
    config.proxyStrategy = .node(name: "Korea 01", port: 19222)
    expectEq(config.proxyStrategy, .node(name: "Korea 01", port: 19222), "node strategy preserved")
    expectEq(config.proxyNodeName, "Korea 01", "node name preserved")
    expectEq(config.proxyServer, "http://127.0.0.1:19222", "dedicated port proxy server")
    expect(!config.proxyStrategy.isDirect, "proxy node is not direct")
    expectEq(config.proxyStrategy.nodeName, "Korea 01", "nodeName helper")

    // 5. Node named DIRECT
    config.proxyStrategy = .node(name: "DIRECT", port: 19222)
    expect(config.proxyStrategy.isDirect, "DIRECT node counts as direct")

    // 6. Custom proxy
    config.proxyStrategy = .custom("socks5://127.0.0.1:1080")
    expectEq(config.proxyStrategy, .custom("socks5://127.0.0.1:1080"), "custom proxy")
    expectEq(config.proxyServer, "socks5://127.0.0.1:1080", "custom proxy server")
}

func testChromeProfileDiscoveryAndDeletePolicy() {
    expectEq(ChromeInstances.inferDebugPort(from: "chrome7300-clean"), 7300, "infer 7300 from chrome7300-clean")
    expectEq(ChromeInstances.inferDebugPort(from: "chrome9223"), 9223, "infer 9223 from chrome9223")
    expectEq(ChromeInstances.inferDebugPort(from: "chrome-dig"), nil, "no port when only letters")
    expectEq(ChromeInstances.inferDebugPort(from: "chrome80"), nil, "ignore tiny numbers < 1024")
    expectEq(ChromeInstances.inferBrowser(from: "edge-9500"), .edge, "infer edge")
    expectEq(ChromeInstances.inferBrowser(from: "brave-work"), .brave, "infer brave")
    expectEq(ChromeInstances.inferBrowser(from: "chrome7300-clean"), .chrome, "infer chrome")

    let fm = FileManager.default
    let root = fm.temporaryDirectory.appendingPathComponent("pharos-chrome-test-\(UUID().uuidString)").path
    let fakeHome = root + "/home"
    let pharosProfiles = fakeHome + "/Library/Application Support/Pharos/Profiles"
    let chrome7300 = fakeHome + "/chrome7300-clean"
    let managedProxy = pharosProfiles + "/chrome-proxyA"
    let unrelatedDir = fakeHome + "/my-notes"
    let documentsDir = fakeHome + "/Documents"
    defer { try? fm.removeItem(atPath: root) }

    try? fm.createDirectory(atPath: chrome7300 + "/Default", withIntermediateDirectories: true)
    try? fm.createDirectory(atPath: managedProxy, withIntermediateDirectories: true)
    try? fm.createDirectory(atPath: unrelatedDir, withIntermediateDirectories: true)
    try? fm.createDirectory(atPath: documentsDir, withIntermediateDirectories: true)
    fm.createFile(atPath: chrome7300 + "/Local State", contents: Data(#"{"profile":{"info_cache":{"Default":{"name":"Test"}}}}"#.utf8))

    let discovered = ChromeInstances.discoverProfileFolders(
        in: ChromeInstances.defaultProfileSearchRoots(homeDirectory: fakeHome),
        excluding: [managedProxy]
    )
    expectEq(discovered.map(\.folderName), ["chrome7300-clean"], "only un-tracked profile folders discovered")
    expectEq(discovered.first?.inferredPort, 7300, "discovered profile infers port 7300")
    expectEq(discovered.first?.profileAccountNames, ["Test"], "discovered profile reads Local State name")

    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: chrome7300, isDefaultProfile: false, isRunning: true, homeDirectory: fakeHome),
        .rejected(.running),
        "reject deleting running browser profile"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: chrome7300, isDefaultProfile: true, isRunning: false, homeDirectory: fakeHome),
        .rejected(.defaultProfile),
        "reject deleting default browser profile"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: documentsDir, isDefaultProfile: false, isRunning: false, homeDirectory: fakeHome),
        .rejected(.protectedDirectory),
        "reject deleting Documents"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: fakeHome, isDefaultProfile: false, isRunning: false, homeDirectory: fakeHome),
        .rejected(.protectedDirectory),
        "reject deleting home folder"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: unrelatedDir, isDefaultProfile: false, isRunning: false, homeDirectory: fakeHome),
        .rejected(.notAProfileDirectory),
        "reject unrelated directory without profile markers"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: chrome7300, isDefaultProfile: false, isRunning: false, homeDirectory: fakeHome),
        .allowed,
        "allow deleting stopped standalone profile folder with markers"
    )
    expectEq(
        ChromeProfileDeletePolicy.evaluate(path: managedProxy, isDefaultProfile: false, isRunning: false, homeDirectory: fakeHome),
        .allowed,
        "allow deleting managed Pharos/Profiles folder"
    )
}
