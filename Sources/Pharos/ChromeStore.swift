import AppKit
import PharosCore

/// Chrome instances: running ones (from ProjectStore's scan) and saved presets.
/// Start launches Chrome directly; Quit sends SIGTERM to the browser process
/// (Chrome's normal shutdown), offering a force quit only if it stays alive.
@MainActor
final class ChromeStore: ObservableObject {
    static let shared = ChromeStore()

    /// A preset and/or a running instance, matched by profile folder.
    @MainActor
    struct Entry: Identifiable {
        let preset: ChromePreset?
        let running: ChromeInstance?

        nonisolated var id: String { preset?.id ?? "running:" + (running?.id ?? "") }
        var isRunning: Bool { running != nil }

        var config: ChromeConfig {
            var c = preset?.config ?? running?.config ?? ChromeConfig()
            if let r = running {
                c.browser = r.config.browser
                if let u = r.config.userDataDir { c.userDataDir = u }
                if let d = r.config.debugPort { c.debugPort = d }
                let key = c.profileKey
                if let overrideStrategy = ChromeStore.shared.activeStrategies[key] {
                    c.proxyStrategy = overrideStrategy
                } else if let preset = preset {
                    c.proxyStrategy = preset.config.proxyStrategy
                } else {
                    c.proxyStrategy = r.config.proxyStrategy
                }
                if let activeNode = ChromeStore.shared.activeNodes[key] {
                    c.proxyNodeName = activeNode
                } else if let presetNode = preset?.config.proxyNodeName {
                    c.proxyNodeName = presetNode
                }
            } else if let preset = preset {
                c = preset.config
                let key = c.profileKey
                if let overrideStrategy = ChromeStore.shared.activeStrategies[key] {
                    c.proxyStrategy = overrideStrategy
                }
                if let activeNode = ChromeStore.shared.activeNodes[key] {
                    c.proxyNodeName = activeNode
                }
            }
            return c
        }
    }

    @Published private(set) var presets: [ChromePreset] = []
    @Published private(set) var activeStrategies: [String: BrowserProxyStrategy] = [:]
    @Published private(set) var activeNodes: [String: String] = [:]
    @Published private(set) var recentNodeNames: [String] = []
    @Published private(set) var folderSizes: [String: UInt64] = [:]
    @Published private(set) var sizing = false
    /// Signed-in profile names per user-data-dir. Read off the main thread and
    /// cached by the file's mtime, so card redraws never touch the disk.
    @Published private(set) var profileNames: [String: [String]] = [:]
    private var profileStamps: [String: Date] = [:]
    private var loadingProfiles: Set<String> = []
    /// Instances that survived SIGTERM; UI offers force quit.
    @Published private(set) var stubborn: Set<String> = []
    /// Instances with a quit in flight; cards show "Quitting…" until the browser exits.
    @Published private(set) var quitting: Set<String> = []
    @Published private(set) var discoveredProfiles: [DiscoveredChromeProfile] = []
    @Published var errorMessage: String?
    @Published var statusMessage: String?
    private var scanningDiscovered = false

    private static let key = "chromePresets.v1"

    private init() {
        let d = UserDefaults.standard
        hiddenBrowsers = Set((d.stringArray(forKey: Self.hiddenKey) ?? []).compactMap(ChromiumBrowser.init))
        defaultBrowser = d.string(forKey: Self.defaultBrowserKey).flatMap(ChromiumBrowser.init)
            ?? installedBrowsers.first ?? .chrome
        if let data = d.data(forKey: Self.key) {
            do {
                presets = try JSONDecoder().decode([ChromePreset].self, from: data)
                for preset in presets {
                    let key = preset.config.profileKey
                    activeStrategies[key] = preset.config.proxyStrategy
                    if let node = preset.config.proxyNodeName {
                        activeNodes[key] = node
                    }
                }
            } catch {
                errorMessage = L10n.shared.chromeLoadFailed
            }
        }
        recentNodeNames = d.stringArray(forKey: "pharos.recentNodeNames") ?? []
    }

    var chromeInstalled: Bool { !installedBrowsers.isEmpty }
    /// Checked once: installing a browser while Pharos runs is rare, and a
    /// stale list only hides the picker entry until the next launch.
    let installedBrowsers = ChromeInstances.installedBrowsers()

    func isInstalled(_ b: ChromiumBrowser) -> Bool { FileManager.default.fileExists(atPath: b.appPath) }

    /// Browsers hidden from the instances page (Settings → Browsers). Presets are kept.
    @Published var hiddenBrowsers: Set<ChromiumBrowser> {
        didSet { UserDefaults.standard.set(hiddenBrowsers.map(\.rawValue).sorted(), forKey: Self.hiddenKey) }
    }
    /// Browser used by "New Instance".
    @Published var defaultBrowser: ChromiumBrowser {
        didSet { UserDefaults.standard.set(defaultBrowser.rawValue, forKey: Self.defaultBrowserKey) }
    }
    private static let hiddenKey = "hiddenBrowsers"
    private static let defaultBrowserKey = "defaultBrowser"

    func isVisible(_ b: ChromiumBrowser) -> Bool { !hiddenBrowsers.contains(b) }

    func setVisible(_ b: ChromiumBrowser, _ visible: Bool) {
        if visible { hiddenBrowsers.remove(b) } else { hiddenBrowsers.insert(b) }
    }

    func resetSettings() {
        hiddenBrowsers = []
        defaultBrowser = installedBrowsers.first ?? .chrome
    }

    func revealDefaultProfile(_ b: ChromiumBrowser) {
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: b.defaultUserDataDir)
    }

    /// Presets and running instances of visible browsers, matched by browser + profile folder.
    func entries(_ running: [ChromeInstance], browser: ChromiumBrowser? = nil) -> [Entry] {
        func key(_ c: ChromeConfig) -> String { c.browser.rawValue + ":" + c.profileKey }
        let shown: (ChromeConfig) -> Bool = { c in
            self.isVisible(c.browser) && (browser == nil || c.browser == browser)
        }
        var byProfile = Dictionary(running.map { (key($0.config), $0) }, uniquingKeysWith: { a, _ in a })
        var out: [Entry] = presets.map { preset in
            Entry(preset: preset, running: byProfile.removeValue(forKey: key(preset.config)))
        }
        out += running.filter { byProfile[key($0.config)] != nil }.map { Entry(preset: nil, running: $0) }
        return out.filter { shown($0.config) }
    }

    /// Browsers that have something to show (installed, or with a preset / running instance).
    func browsersInUse(_ running: [ChromeInstance]) -> [ChromiumBrowser] {
        let used = Set(presets.map(\.config.browser) + running.map(\.config.browser))
        return ChromiumBrowser.allCases.filter { isVisible($0) && (used.contains($0) || isInstalled($0)) }
    }

    func preset(id: String) -> ChromePreset? { presets.first { $0.id == id } }

    // MARK: - Presets

    func save(_ instance: ChromeInstance) {
        var c = instance.config
        let key = c.profileKey
        if let s = activeStrategies[key] { c.proxyStrategy = s }
        if let n = activeNodes[key] { c.proxyNodeName = n }
        guard !presets.contains(where: { $0.config.browser == c.browser && $0.config.profileKey == c.profileKey }) else { return }
        presets.append(ChromePreset(name: defaultName(c), config: c))
        persist()
    }

    /// The instance was relaunched with different flags than the preset stores.
    func adopt(_ instance: ChromeInstance, into presetID: String) {
        guard let i = presets.firstIndex(where: { $0.id == presetID }) else { return }
        var c = instance.config
        let key = c.profileKey
        if let s = activeStrategies[key] { c.proxyStrategy = s }
        if let n = activeNodes[key] { c.proxyNodeName = n }
        presets[i].config = c
        persist()
    }

    func copyCommand(_ config: ChromeConfig) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ChromeInstances.shellCommand(config), forType: .string)
    }

    /// Builds an unsaved draft preset pre-populated with the next available debug port.
    /// Does not mutate `presets` until the user explicitly confirms in the config card.
    func makeDraftPreset(browser: ChromiumBrowser? = nil) -> ChromePreset {
        let b = browser ?? defaultBrowser
        let used = Set(presets.compactMap(\.config.debugPort))
        let port = (9222...9999).first { !used.contains(UInt16($0)) }.map(UInt16.init) ?? 9222
        let folder = b == .chrome ? "chrome" : b.rawValue.lowercased()
        return ChromePreset(
            name: "\(b.appName) \(port)",
            config: ChromeConfig(
                browser: b,
                userDataDir: NSHomeDirectory() + "/\(folder)\(port)",
                debugPort: port,
                extraFlags: ["--no-first-run", "--no-default-browser-check"]
            )
        )
    }

    @discardableResult
    func addPreset(browser: ChromiumBrowser? = nil) -> String {
        let preset = makeDraftPreset(browser: browser)
        presets.append(preset)
        persist()
        return preset.id
    }

    /// Updates an existing preset or inserts a newly created draft preset.
    func saveOrInsert(_ preset: ChromePreset) {
        if let i = presets.firstIndex(where: { $0.id == preset.id }) {
            presets[i] = preset
        } else {
            presets.append(preset)
        }
        let key = preset.config.profileKey
        activeStrategies[key] = preset.config.proxyStrategy
        if let node = preset.config.proxyNodeName {
            activeNodes[key] = node
        } else {
            activeNodes.removeValue(forKey: key)
        }
        persist()
    }

    func update(_ preset: ChromePreset) {
        guard let i = presets.firstIndex(where: { $0.id == preset.id }) else { return }
        presets[i] = preset
        let key = preset.config.profileKey
        activeStrategies[key] = preset.config.proxyStrategy
        if let node = preset.config.proxyNodeName {
            activeNodes[key] = node
        } else {
            activeNodes.removeValue(forKey: key)
        }
        persist()
    }

    func remove(id: String) {
        if let p = presets.first(where: { $0.id == id }) {
            activeStrategies.removeValue(forKey: p.config.profileKey)
            activeNodes.removeValue(forKey: p.config.profileKey)
        }
        presets.removeAll { $0.id == id }
        persist()
    }

    /// Adds an existing profile directory from disk (e.g. `~/chrome7300-clean`), inferring browser & port.
    @discardableResult
    func addProfileFolder(_ rawPath: String, browser: ChromiumBrowser? = nil, running: [ChromeInstance] = []) -> String {
        let normalized = WorkspaceMatcher.normalize(rawPath)
        let folderName = (normalized as NSString).lastPathComponent
        let chosenBrowser = browser ?? ChromeInstances.inferBrowser(from: folderName, fallback: defaultBrowser)
        if let existing = presets.first(where: { WorkspaceMatcher.normalize($0.config.profileKey) == normalized }) {
            return existing.id
        }
        let port = ChromeInstances.inferDebugPort(from: folderName)
        let config = ChromeConfig(
            browser: chosenBrowser,
            userDataDir: normalized,
            debugPort: port,
            extraFlags: ["--no-first-run", "--no-default-browser-check"]
        )
        let preset = ChromePreset(name: folderName.isEmpty ? chosenBrowser.appName : folderName, config: config)
        presets.append(preset)
        persist()
        loadProfileNames([normalized])
        refreshDiscoveredProfiles(running: running)
        return preset.id
    }

    func refreshDiscoveredProfiles(running: [ChromeInstance]) {
        guard !scanningDiscovered else { return }
        scanningDiscovered = true
        let trackedKeys = Set(presets.map { WorkspaceMatcher.normalize($0.config.profileKey) })
            .union(running.map { WorkspaceMatcher.normalize($0.config.profileKey) })
        let fallback = defaultBrowser
        Task { [weak self] in
            let found = await Task.detached(priority: .utility) {
                ChromeInstances.discoverProfileFolders(excluding: trackedKeys, fallbackBrowser: fallback)
            }.value
            guard let self else { return }
            self.scanningDiscovered = false
            if found != self.discoveredProfiles {
                self.discoveredProfiles = found
            }
        }
    }

    /// Picks the folder most likely to contain user browser profile directories (`~/chrome*` or `Pharos/Profiles`).
    func bestProfilesDirectoryForFinder() -> String {
        let home = WorkspaceMatcher.normalize(NSHomeDirectory())
        if let firstCustom = discoveredProfiles.first ?? presets.compactMap({ p -> DiscoveredChromeProfile? in
            guard !p.config.isDefaultProfile else { return nil }
            let key = WorkspaceMatcher.normalize(p.config.profileKey)
            return DiscoveredChromeProfile(path: key, folderName: (key as NSString).lastPathComponent)
        }).first {
            return WorkspaceMatcher.normalize((firstCustom.path as NSString).deletingLastPathComponent)
        }
        let pharosProfiles = home + "/Library/Application Support/Pharos/Profiles"
        if FileManager.default.fileExists(atPath: pharosProfiles) {
            return pharosProfiles
        }
        return home
    }

    func openProfilesDirectoryInFinder() {
        let root = bestProfilesDirectoryForFinder()
        if let highlight = discoveredProfiles.first(where: {
            WorkspaceMatcher.normalize(($0.path as NSString).deletingLastPathComponent) == root
        })?.path {
            NSWorkspace.shared.selectFile(highlight, inFileViewerRootedAtPath: root)
        } else {
            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: root)
        }
    }

    func pickProfileFolderInFinder(initialPath: String? = nil) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        let dir = initialPath ?? bestProfilesDirectoryForFinder()
        if !dir.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: dir)
        }
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return WorkspaceMatcher.normalize(url.path)
    }

    func deleteProfileFolder(
        path: String,
        displayName: String,
        presetID: String?,
        isDefaultProfile: Bool,
        isRunning: Bool,
        running: [ChromeInstance]
    ) {
        let l10n = L10n.shared
        let decision = ChromeProfileDeletePolicy.evaluate(
            path: path,
            isDefaultProfile: isDefaultProfile,
            isRunning: isRunning
        )
        switch decision {
        case .rejected(.running):
            errorMessage = l10n.deleteProfileRejectedRunning
            return
        case .rejected(.defaultProfile):
            errorMessage = l10n.deleteProfileRejectedDefault
            return
        case .rejected(.protectedDirectory):
            errorMessage = l10n.deleteProfileRejectedProtected
            return
        case .rejected(.notFound), .rejected(.notAProfileDirectory):
            errorMessage = l10n.deleteProfileRejectedInvalid
            return
        case .allowed:
            break
        }

        let normalized = WorkspaceMatcher.normalize(path)
        do {
            try FileManager.default.trashItem(at: URL(fileURLWithPath: normalized), resultingItemURL: nil)
        } catch {
            errorMessage = l10n.deleteProfileFailed(error.localizedDescription)
            return
        }

        if let presetID {
            remove(id: presetID)
        }
        folderSizes.removeValue(forKey: normalized)
        profileNames.removeValue(forKey: normalized)
        profileStamps.removeValue(forKey: normalized)
        statusMessage = l10n.deleteProfileSuccess(displayName)
        refreshDiscoveredProfiles(running: running)
    }

    func add(_ imported: [ChromePreset]) {
        guard !imported.isEmpty else { return }
        presets += imported
        persist()
    }

    // MARK: - Actions

    /// Launches or restarts the user's main/original browser profile with the specified proxy strategy.
    /// If the main profile is currently running, it is gracefully quit and relaunched with the new proxy.
    func launchMainWithProxy(
        browser: ChromiumBrowser? = nil,
        strategy: BrowserProxyStrategy,
        running: [ChromeInstance],
        listening: Set<UInt16>,
        then refresh: @escaping () async -> Void
    ) {
        let b = browser ?? defaultBrowser
        var config = ChromeConfig(browser: b, userDataDir: nil)
        config.proxyStrategy = strategy

        if let existing = running.first(where: { $0.config.browser == b && $0.config.isDefaultProfile }) {
            relaunch(existing, with: config, then: refresh)
        } else {
            start(config, running: running, listening: listening)
        }
    }

    /// Launches an isolated profile with a designated proxy strategy (Proxy A, Proxy B, etc.).
    func launchIsolated(
        name: String,
        folderName: String,
        strategy: BrowserProxyStrategy,
        browser: ChromiumBrowser? = nil,
        port: UInt16? = nil,
        running: [ChromeInstance],
        listening: Set<UInt16>
    ) {
        let b = browser ?? defaultBrowser
        let dir = NSHomeDirectory() + "/Library/Application Support/Pharos/Profiles/" + folderName
        var config = ChromeConfig(
            browser: b,
            userDataDir: dir,
            debugPort: port,
            extraFlags: ["--no-first-run", "--no-default-browser-check"]
        )
        config.proxyStrategy = strategy
        if let idx = presets.firstIndex(where: { $0.config.browser == b && $0.config.profileKey == config.profileKey }) {
            presets[idx].config.proxyStrategy = strategy
            persist()
        } else {
            presets.append(ChromePreset(name: name, config: config))
            persist()
        }
        start(config, running: running, listening: listening)
    }

    /// Relaunches a running browser instance with new flags after graceful termination.
    func relaunch(_ instance: ChromeInstance, with config: ChromeConfig, then refresh: @escaping () async -> Void) {
        guard instance.pid > 1, instance.pid != getpid() else { return }
        ProcessControl.send(.terminate, to: [instance.pid])
        stubborn.remove(instance.id)
        Task { [weak self] in
            for _ in 0..<45 {
                try? await Task.sleep(for: .milliseconds(100))
                if !ProcessControl.isAlive(instance.pid) { break }
            }
            guard let self else { return }
            await refresh()
            self.start(config, running: [], listening: [])
            try? await Task.sleep(for: .milliseconds(300))
            await refresh()
        }
    }

    /// Records a chosen node to recent history (max 6 items).
    func recordRecentNode(_ name: String) {
        guard !name.isEmpty, name != "DIRECT" else { return }
        var list = recentNodeNames.filter { $0 != name }
        list.insert(name, at: 0)
        if list.count > 6 { list = Array(list.prefix(6)) }
        recentNodeNames = list
        UserDefaults.standard.set(list, forKey: "pharos.recentNodeNames")
    }

    /// Updates or assigns proxy strategy to an instance/preset.
    func updateProxyStrategy(_ strategy: BrowserProxyStrategy, for entry: Entry) {
        let key = entry.config.profileKey
        activeStrategies[key] = strategy
        if case .node(let name, _) = strategy {
            activeNodes[key] = name
            recordRecentNode(name)
        } else {
            activeNodes.removeValue(forKey: key)
        }

        if let preset = entry.preset {
            var p = preset
            p.config.proxyStrategy = strategy
            if case .node(let name, _) = strategy {
                p.config.proxyNodeName = name
            } else {
                p.config.proxyNodeName = nil
            }
            update(p)
        } else if let r = entry.running {
            var c = r.config
            c.proxyStrategy = strategy
            if case .node(let name, _) = strategy {
                c.proxyNodeName = name
            } else {
                c.proxyNodeName = nil
            }
            let preset = ChromePreset(name: defaultName(c), config: c)
            presets.append(preset)
            persist()
        }
    }

    /// Launches a Pure Direct (zero proxy) browser instance to isolate local localhost debugging.
    func launchDirect(browser: ChromiumBrowser? = nil, running: [ChromeInstance], listening: Set<UInt16>) {
        let b = browser ?? defaultBrowser
        let config = ChromeInstances.directConfig(for: b)
        start(config, running: running, listening: listening)
    }

    /// Launches a Clash-routed browser instance for external documentation & AI services.
    func launchClash(browser: ChromiumBrowser? = nil, port: Int = 7890, running: [ChromeInstance], listening: Set<UInt16>) {
        let b = browser ?? defaultBrowser
        let config = ChromeInstances.clashConfig(for: b, port: port)
        start(config, running: running, listening: listening)
    }

    /// Starts a Chrome instance, ensuring that any instance-specific Mihomo listener
    /// and proxy node group are mounted and active before launch.
    func startWithNodeCheck(_ config: ChromeConfig, running: [ChromeInstance], listening: Set<UInt16>) {
        Task { @MainActor in
            if ClashStore.shared.snapshot.isRunning {
                try? await ClashStore.shared.ensureInstanceListener(config: config)
                if case .node(let name, _) = config.proxyStrategy {
                    _ = await ClashStore.shared.switchProxy(groupName: config.dedicatedGroupName, nodeName: name)
                } else if config.proxyStrategy.isDirect {
                    _ = await ClashStore.shared.switchProxy(groupName: config.dedicatedGroupName, nodeName: "DIRECT")
                }
            }
            self.start(config, running: running, listening: listening)
        }
    }

    func start(_ config: ChromeConfig, running: [ChromeInstance], listening: Set<UInt16>) {
        let l10n = L10n.shared
        guard isInstalled(config.browser) else { errorMessage = l10n.browserNotInstalled(config.browser.appName); return }
        let problems = ChromeInstances.problems(for: config, running: running, listeningPorts: listening)
        if problems.contains(.alreadyRunning) { errorMessage = l10n.chromeAlreadyRunning; return }
        if let port = problems.compactMap({ if case .portInUse(let p) = $0 { return p } else { return nil } }).first {
            errorMessage = l10n.portInUse(port)
            return
        }
        if let dir = config.userDataDir, !config.isDefaultProfile {
            do { try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true) }
            catch { errorMessage = l10n.chromeStartFailed(error.localizedDescription); return }
        }
        // `open -n` starts a separate Chrome app instance with these flags,
        // the same as launching it from a terminal; it isn't our child.
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        p.arguments = ["-na", config.browser.appPath, "--args"] + ChromeInstances.launchArguments(config)
        let errPipe = Pipe()
        p.standardError = errPipe
        p.terminationHandler = { [weak self] proc in
            guard proc.terminationStatus != 0 else { return }
            let msg = String(decoding: errPipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            Task { @MainActor in
                self?.errorMessage = L10n.shared.chromeStartFailed(msg.isEmpty ? "exit \(proc.terminationStatus)" : msg)
            }
        }
        do { try p.run() } catch { errorMessage = l10n.chromeStartFailed(error.localizedDescription) }
    }

    /// SIGTERM the browser main process (a normal Chrome shutdown), then poll; the card
    /// goes away as soon as it exits. Still alive after 3 s → offer force quit.
    func quit(_ instance: ChromeInstance, removed: @escaping @MainActor (String) -> Void = { _ in },
              then refresh: @escaping () async -> Void) {
        guard instance.pid > 1, instance.pid != getpid() else { return }
        let key = instance.id
        quitting.insert(key)
        ProcessControl.send(.terminate, to: [instance.pid])
        Task { [weak self] in
            let exited = await ProcessControl.waitForExit([instance.pid], timeout: 3)
            guard let self else { return }
            if exited {
                removed(key)
            } else {
                self.stubborn.insert(key)
            }
            self.quitting.remove(key)
            await refresh()
        }
    }

    func forceQuit(_ instance: ChromeInstance, removed: @escaping @MainActor (String) -> Void = { _ in },
                   then refresh: @escaping () async -> Void) {
        let me = getpid()
        let pids = instance.allPIDs.filter { $0 > 1 && $0 != me }
        let key = instance.id
        quitting.insert(key)
        stubborn.remove(key)
        ProcessControl.send(.kill, to: pids)
        Task { [weak self] in
            _ = await ProcessControl.waitForExit(pids, timeout: 1.5)
            removed(key)
            self?.quitting.remove(key)
            await refresh()
        }
    }

    func clearStubborn(keeping alive: Set<String>) {
        let next = stubborn.intersection(alive)
        if next != stubborn { stubborn = next }
    }

    func openDevToolsList(port: UInt16) {
        if let url = URL(string: "http://127.0.0.1:\(port)") { NSWorkspace.shared.open(url) }
    }

    func reveal(_ config: ChromeConfig) {
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: config.profileKey)
    }

    /// Profile folders can be GBs; measured on demand, off the main thread.
    func measureSizes(_ dirs: [String]) {
        guard !sizing else { return }
        sizing = true
        Task { [weak self] in
            let sizes = await Task.detached(priority: .utility) {
                Dictionary(dirs.map { ($0, ChromeInstances.folderSize($0)) }, uniquingKeysWith: { a, _ in a })
            }.value
            self?.folderSizes = sizes
            self?.sizing = false
        }
    }

    // MARK: - Private

    /// Reloads names only for folders whose "Local State" changed since last time.
    func loadProfileNames(_ dirs: [String]) {
        let todo = Set(dirs).subtracting(loadingProfiles)
        guard !todo.isEmpty else { return }
        loadingProfiles.formUnion(todo)
        let known = profileStamps
        Task { [weak self] in
            let result = await Task.detached(priority: .utility) { () -> [(String, Date?, [String])?] in
                todo.map { dir in
                    let stamp = (try? FileManager.default.attributesOfItem(atPath: dir + "/Local State"))?[.modificationDate] as? Date
                    if let stamp, known[dir] == stamp { return nil }
                    return (dir, stamp, ChromeInstances.profileNames(in: dir))
                }
            }.value
            guard let self else { return }
            self.loadingProfiles.subtract(todo)
            var names = self.profileNames
            for case let (dir, stamp, list)? in result {
                names[dir] = list
                self.profileStamps[dir] = stamp
            }
            if names != self.profileNames { self.profileNames = names }
        }
    }

    private func defaultName(_ c: ChromeConfig) -> String {
        if c.isDefaultProfile { return L10n.shared.browserMain(c.browser.appName) }
        let folder = (c.profileKey as NSString).lastPathComponent
        return c.debugPort.map { "\(folder) · \($0)" } ?? folder
    }

    private func persist() {
        do { UserDefaults.standard.set(try JSONEncoder().encode(presets), forKey: Self.key) }
        catch { errorMessage = L10n.shared.chromeSaveFailed }
    }
}
