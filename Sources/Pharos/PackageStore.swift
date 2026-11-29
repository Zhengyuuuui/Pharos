import Foundation
import AppKit
import PharosCore

public enum ProjectDepFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case prod
    case dev
    case missing

    public var id: String { rawValue }
}

@MainActor
final class PackageStore: ObservableObject {
    static let shared = PackageStore()

    // MARK: - Published Data State
    @Published private(set) var globalCliTools: [LocalPackageItem] = [] {
        didSet { recomputeFilteredCli() }
    }
    @Published private(set) var cacheRepos: [PackageCacheRepoSummary] = []
    @Published private(set) var detectedProjects: [ProjectDependencySummary] = []
    @Published var selectedProjectSummary: ProjectDependencySummary? = nil {
        didSet { recomputeFilteredProject() }
    }
    @Published private(set) var isScanning = false
    @Published var lastScanTime: Date? = nil

    // MARK: - Filters & Selection
    @Published var onlyFeatured: Bool = false {
        didSet { recomputeFilteredCli() }
    }
    @Published var selectedEcosystem: PackageEcosystem? = nil {
        didSet { recomputeFilteredCli() }
    }
    @Published var cliSearchQuery: String = "" {
        didSet { recomputeFilteredCli() }
    }
    @Published var projectSearchQuery: String = "" {
        didSet { recomputeFilteredProject() }
    }
    @Published var projectFilter: ProjectDepFilter = .all {
        didSet { recomputeFilteredProject() }
    }
    @Published var selectedCliId: String? = nil

    // MARK: - Display Preferences
    private static let depsModeKey = "Pharos.projectDepsDisplayMode"
    @Published var projectDepsDisplayMode: PackageDepsDisplayMode {
        didSet {
            UserDefaults.standard.set(projectDepsDisplayMode.rawValue, forKey: Self.depsModeKey)
        }
    }

    // MARK: - Filtered Views
    @Published private(set) var filteredCliTools: [LocalPackageItem] = []
    @Published private(set) var featuredShelfTools: [LocalPackageItem] = []
    @Published private(set) var filteredProjectPackages: [LocalPackageItem] = []

    // MARK: - Metric Summaries
    private var cachedGlobalCliCount: Int? = nil
    private var cachedFeaturedCliCount: Int? = nil
    private var cachedTotalCacheSize: UInt64? = nil
    private var cachedTotalCacheCount: Int? = nil

    var globalCliCount: Int { cachedGlobalCliCount ?? globalCliTools.count }
    var featuredCliTools: [LocalPackageItem] { globalCliTools.filter(\.isFeatured) }
    var featuredCliCount: Int { cachedFeaturedCliCount ?? featuredCliTools.count }
    var totalCacheSize: UInt64 { cachedTotalCacheSize ?? cacheRepos.reduce(0) { $0 + $1.fileSizeBytes } }
    var totalCacheCount: Int { cachedTotalCacheCount ?? cacheRepos.count }

    func cliCount(for eco: PackageEcosystem) -> Int {
        globalCliTools.filter { $0.ecosystem == eco }.count
    }

    private var hasScanned = false
    private var isHeavyCacheReleased = false

    private init() {
        if let saved = UserDefaults.standard.string(forKey: Self.depsModeKey),
           let mode = PackageDepsDisplayMode(rawValue: saved) {
            self.projectDepsDisplayMode = mode
        } else {
            self.projectDepsDisplayMode = .bundleOnly
        }
        // Lazy initialization: do not scan in init(). Scanned on-demand when PackageView appears.
    }

    func applyMockData(tools: [LocalPackageItem], caches: [PackageCacheRepoSummary]) {
        self.globalCliTools = tools
        self.cacheRepos = caches
        self.cachedGlobalCliCount = tools.count
        self.cachedTotalCacheCount = caches.count
        self.cachedTotalCacheSize = caches.reduce(0) { $0 + $1.fileSizeBytes }
        self.recomputeFilteredCli()
    }

    func resetSettings() {
        projectDepsDisplayMode = .bundleOnly
    }

    func scanIfNeeded() {
        if !hasScanned || isHeavyCacheReleased {
            isHeavyCacheReleased = false
            scanAll()
        }
    }

    // MARK: - Scanning
    func scanAll() {
        if DemoMode.isEnabled { return }
        guard !isScanning else { return }
        isScanning = true
        hasScanned = true

        // 收集已知活跃项目、收藏工作区与各 AI 编辑器的工作区路径
        var activeRoots = Set<String>()
        if let store = AppDelegate.shared?.store {
            for p in store.projects {
                if let dir = p.directory, !dir.isEmpty {
                    activeRoots.insert(dir)
                }
            }
        }
        for fav in WorkspaceStore.shared.favorites {
            activeRoots.insert(fav.directory)
        }
        for e in AgentChatStore.shared.entries {
            if let ws = e.workspacePath, !ws.isEmpty {
                activeRoots.insert(ws)
            }
        }
        let initialRoots = Array(activeRoots)

        Task.detached(priority: .userInitiated) { [weak self] in
            // 第一阶段：快速扫描 CLI、全局缓存仓与项目声明清单（跳过未命中缓存的依赖目录递归体积计算，保证首屏秒开）
            let (clis, caches, initialSummaries) = autoreleasepool {
                let clis = PackageScanner.scanGlobalCliTools()
                let caches = PackageScanner.scanCacheRepositories()

                // 探索系统常见开发者目录与已知活跃项目
                var allRoots = Set(initialRoots)
                for path in PackageScanner.discoverProjectPaths(maxDepth: 3) {
                    allRoots.insert(path)
                }

                var summaries: [ProjectDependencySummary] = []
                for path in allRoots {
                    if let summary = PackageScanner.scanProjectDependencies(projectPath: path, includeCacheSize: false) {
                        summaries.append(summary)
                    }
                }
                return (clis, caches, summaries.sorted { $0.name.lowercased() < $1.name.lowercased() })
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.cachedGlobalCliCount = nil
                self.cachedFeaturedCliCount = nil
                self.cachedTotalCacheSize = nil
                self.cachedTotalCacheCount = nil
                self.globalCliTools = clis
                self.cacheRepos = caches
                self.detectedProjects = initialSummaries
                if self.selectedProjectSummary == nil {
                    self.selectedProjectSummary = self.detectedProjects.first
                } else if let currentRoot = self.selectedProjectSummary?.rootPath,
                          let updated = self.detectedProjects.first(where: { $0.rootPath == currentRoot }) {
                    self.selectedProjectSummary = updated
                }
                self.lastScanTime = Date()
                self.isScanning = false
                self.recomputeFilteredCli()
                self.recomputeFilteredProject()
                malloc_zone_pressure_relief(nil, 0)
            }

            // 第二阶段：后台渐进式回填各项目主依赖目录体积（命中 mtime 缓存时 O(1) 返回）
            for summary in initialSummaries where summary.dependenciesSizeBytes == 0 && summary.cacheDirectoryName != nil {
                let computedSize = autoreleasepool {
                    PackageScanner.computeProjectCacheSize(for: summary)
                }
                guard computedSize > 0 else { continue }
                await MainActor.run { [weak self] in
                    guard let self else { return }
                    guard let idx = self.detectedProjects.firstIndex(where: { $0.rootPath == summary.rootPath }) else { return }
                    let current = self.detectedProjects[idx]
                    let updated = ProjectDependencySummary(
                        id: current.id,
                        name: current.name,
                        rootPath: current.rootPath,
                        ecosystem: current.ecosystem,
                        dependenciesSizeBytes: computedSize,
                        directDependenciesCount: current.directDependenciesCount,
                        missingDependenciesCount: current.missingDependenciesCount,
                        packages: current.packages,
                        cacheDirectoryName: current.cacheDirectoryName
                    )
                    self.detectedProjects[idx] = updated
                    if self.selectedProjectSummary?.rootPath == updated.rootPath {
                        self.selectedProjectSummary = updated
                    }
                }
            }
            _ = await MainActor.run {
                malloc_zone_pressure_relief(nil, 0)
            }
        }
    }

    /// Releases heavy dependency package lists and global CLI tool models while keeping
    /// project summary metadata and numeric counts to drop memory footprint.
    func releaseHeavyCache() {
        guard !detectedProjects.isEmpty || !globalCliTools.isEmpty || !cacheRepos.isEmpty else { return }
        isHeavyCacheReleased = true

        // Cache summary numbers before clearing arrays so status rows remain responsive
        cachedGlobalCliCount = globalCliTools.count
        cachedFeaturedCliCount = featuredCliTools.count
        cachedTotalCacheSize = cacheRepos.reduce(0) { $0 + $1.fileSizeBytes }
        cachedTotalCacheCount = cacheRepos.count

        // Release detailed package items from detected projects
        detectedProjects = detectedProjects.map { p in
            guard !p.packages.isEmpty else { return p }
            return ProjectDependencySummary(
                id: p.id,
                name: p.name,
                rootPath: p.rootPath,
                ecosystem: p.ecosystem,
                dependenciesSizeBytes: p.dependenciesSizeBytes,
                directDependenciesCount: p.directDependenciesCount,
                missingDependenciesCount: p.missingDependenciesCount,
                packages: [], // Free detailed package items
                cacheDirectoryName: p.cacheDirectoryName
            )
        }

        // Release global CLI lists and cache repos
        globalCliTools = []
        filteredCliTools = []
        featuredShelfTools = []
        cacheRepos = []

        recomputeFilteredProject()
        malloc_zone_pressure_relief(nil, 0)
    }

    func scanProject(at path: String) {
        Task.detached(priority: .userInitiated) { [weak self] in
            let summary = PackageScanner.scanProjectDependencies(projectPath: path)
            await MainActor.run { [weak self] in
                guard let self, let summary else { return }
                if let idx = self.detectedProjects.firstIndex(where: { $0.rootPath == summary.rootPath }) {
                    self.detectedProjects[idx] = summary
                } else {
                    self.detectedProjects.append(summary)
                }
                self.selectedProjectSummary = summary
            }
        }
    }

    // MARK: - Bundle Deletion
    @Published private(set) var isDeletingBundle = false
    @Published var deleteBundleError: String? = nil
    @Published var deleteBundleSuccess: String? = nil

    func deleteDependencyBundle(for summary: ProjectDependencySummary) {
        guard !isDeletingBundle else { return }
        let bundleName = summary.primaryBundleName
        let bundlePath = summary.primaryBundlePath
        let rootPath = summary.rootPath

        guard !bundleName.isEmpty, bundleName != "/", bundleName != "." else { return }
        guard bundlePath != rootPath, bundlePath.hasPrefix(rootPath + "/") else { return }

        isDeletingBundle = true
        deleteBundleError = nil
        deleteBundleSuccess = nil

        Task.detached(priority: .userInitiated) { [weak self] in
            let failureMsg: String?
            do {
                try PackageScanner.deleteProjectDependencyBundle(at: bundlePath, projectRoot: rootPath)
                failureMsg = nil
            } catch {
                failureMsg = error.localizedDescription
            }

            let refreshed = PackageScanner.scanProjectDependencies(projectPath: rootPath)
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.isDeletingBundle = false
                if let err = failureMsg {
                    self.deleteBundleError = err
                } else {
                    self.deleteBundleSuccess = bundleName
                }
                if let refreshed {
                    if let idx = self.detectedProjects.firstIndex(where: { $0.rootPath == refreshed.rootPath }) {
                        self.detectedProjects[idx] = refreshed
                    } else {
                        self.detectedProjects.append(refreshed)
                    }
                    self.selectedProjectSummary = refreshed
                }
                self.recomputeFilteredProject()
            }
        }
    }

    // MARK: - Filtering Logic

    private func recomputeFilteredCli() {
        var items = globalCliTools
        if onlyFeatured {
            items = items.filter(\.isFeatured)
        }
        if let eco = selectedEcosystem {
            items = items.filter { $0.ecosystem == eco }
        }
        let q = cliSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            items = items.filter {
                $0.name.lowercased().contains(q) ||
                ($0.summary?.lowercased().contains(q) ?? false) ||
                ($0.categoryTag?.lowercased().contains(q) ?? false) ||
                $0.installPath.lowercased().contains(q) ||
                ($0.executablePath?.lowercased().contains(q) ?? false)
            }
        }
        filteredCliTools = items

        // Precompute shelf items (only featured, deduplicated aliases)
        var shelf = globalCliTools.filter(\.isFeatured)
        if let eco = selectedEcosystem {
            shelf = shelf.filter { $0.ecosystem == eco }
        }
        if !q.isEmpty {
            shelf = shelf.filter {
                $0.name.lowercased().contains(q) ||
                ($0.summary?.lowercased().contains(q) ?? false) ||
                ($0.categoryTag?.lowercased().contains(q) ?? false)
            }
        }
        let secondaryAliases: Set<String> = [
            "cbc", "codebuddy-code", "cbc-prewarm",
            "cf-wrangler", "wrangler2",
            "rea-agents",
            "bunx",
            "pnpx",
            "yarnpkg",
            "uvx"
        ]
        let hasPrimary = Set(shelf.map(\.name))
        featuredShelfTools = shelf.filter { item in
            if secondaryAliases.contains(item.name) {
                switch item.name {
                case "cbc", "codebuddy-code", "cbc-prewarm": return !hasPrimary.contains("codebuddy")
                case "cf-wrangler", "wrangler2": return !hasPrimary.contains("wrangler")
                case "rea-agents": return !hasPrimary.contains("rea")
                case "bunx": return !hasPrimary.contains("bun")
                case "pnpx": return !hasPrimary.contains("pnpm")
                case "yarnpkg": return !hasPrimary.contains("yarn")
                case "uvx": return !hasPrimary.contains("uv")
                default: return true
                }
            }
            return true
        }
    }

    private func recomputeFilteredProject() {
        guard let summary = selectedProjectSummary else {
            filteredProjectPackages = []
            return
        }
        var pkgs = summary.packages

        switch projectFilter {
        case .all:
            break
        case .prod:
            pkgs = pkgs.filter { !$0.isDevDependency }
        case .dev:
            pkgs = pkgs.filter { $0.isDevDependency }
        case .missing:
            pkgs = pkgs.filter { $0.healthStatus == .missing }
        }

        let q = projectSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            pkgs = pkgs.filter {
                $0.name.lowercased().contains(q) ||
                ($0.summary?.lowercased().contains(q) ?? false) ||
                ($0.license?.lowercased().contains(q) ?? false)
            }
        }
        filteredProjectPackages = pkgs
    }

    // MARK: - Actions
    func revealInFinder(path: String) {
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
        } else {
            let parent = (path as NSString).deletingLastPathComponent
            if FileManager.default.fileExists(atPath: parent) {
                NSWorkspace.shared.selectFile(parent, inFileViewerRootedAtPath: "")
            }
        }
    }

    private func executeScriptInTerminal(script: String, prefix: String) {
        let tempScriptUrl = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("pharos-\(prefix)-\(UUID().uuidString).command")
        do {
            try LaunchScript.write(script, to: tempScriptUrl)
            NSWorkspace.shared.open(tempScriptUrl)
            // Schedule cleanup of the temporary command script 5 seconds after invocation
            // so Terminal has already ingested it into its shell session without leaving /tmp clutter.
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 5.0) {
                try? FileManager.default.removeItem(at: tempScriptUrl)
            }
        } catch {
            print("Failed to run \(prefix) script in terminal: \(error)")
            try? FileManager.default.removeItem(at: tempScriptUrl)
        }
    }

    func testInTerminal(command: String, in directory: String? = nil) {
        if DemoMode.isEnabled { return }
        let workDir = directory ?? NSHomeDirectory()
        let title = "Pharos: \(command)"
        let script = LaunchScript.contents(
            directory: workDir,
            command: "\(command) --help",
            title: title,
            shell: nil,
            interactiveLogin: true
        )
        executeScriptInTerminal(script: script, prefix: "test")
    }

    func uninstallInTerminal(item: LocalPackageItem) {
        if DemoMode.isEnabled {
            self.globalCliTools.removeAll { $0.id == item.id }
            return
        }
        let cmd = item.uninstallCommand
        let title = "Pharos: Uninstall \(item.name)"
        let script = LaunchScript.contents(
            directory: NSHomeDirectory(),
            command: cmd,
            title: title,
            shell: nil,
            interactiveLogin: true
        )
        executeScriptInTerminal(script: script, prefix: "uninstall")
    }

    // MARK: - Homebrew Control & Management
    func runTerminalCommand(_ command: String, title: String) {
        if DemoMode.isEnabled { return }
        let script = LaunchScript.contents(
            directory: NSHomeDirectory(),
            command: command,
            title: "Pharos: \(title)",
            shell: nil,
            interactiveLogin: true
        )
        executeScriptInTerminal(script: script, prefix: "brew")
    }

    func runHomebrewCleanup() {
        runTerminalCommand("brew cleanup --prune=all", title: "Homebrew Cleanup")
    }

    func runHomebrewDoctor() {
        runTerminalCommand("brew doctor", title: "Homebrew Doctor")
    }

    func runHomebrewOutdated() {
        runTerminalCommand("brew outdated", title: "Homebrew Outdated Packages")
    }

    func runHomebrewServices() {
        runTerminalCommand("brew services list", title: "Homebrew Services")
    }

    @Published var homebrewCleanFeedback: String? = nil

    func cleanHomebrewCacheDirectly() {
        Task.detached(priority: .userInitiated) { [weak self] in
            let target = DiskCleaner.Target(
                id: "homebrew",
                path: NSHomeDirectory() + "/Library/Caches/Homebrew",
                title: "homebrew",
                group: .packages,
                maxAgeDays: nil
            )
            let result = DiskCleaner.cleanOne(target)
            let caches = PackageScanner.scanCacheRepositories()
            await MainActor.run { [weak self] in
                guard let self else { return }
                self.cacheRepos = caches
                self.homebrewCleanFeedback = ByteFormat.disk(result.freedBytes)
            }
        }
    }
}
