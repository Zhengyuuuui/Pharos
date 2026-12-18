import Darwin
import Foundation

public enum CLIInstallArchitecture: Equatable, Sendable {
    case appleSilicon
    case intel

    public static var current: CLIInstallArchitecture {
        #if arch(arm64)
        return .appleSilicon
        #else
        return .intel
        #endif
    }

    /// Standard PATH directories for this CPU architecture.
    /// - Apple Silicon: Homebrew lives at `/opt/homebrew/bin` (usually user-writable),
    ///   with `/usr/local/bin` (present in macOS `/etc/paths`) as system-wide fallback.
    /// - Intel: `/usr/local/bin` is both macOS `/etc/paths` and Intel Homebrew's prefix;
    ///   `/opt/homebrew/bin` is not in Intel macOS default PATH.
    public var defaultCandidateDirectories: [String] {
        switch self {
        case .appleSilicon:
            return ["/opt/homebrew/bin", "/usr/local/bin"]
        case .intel:
            return ["/usr/local/bin"]
        }
    }
}

public enum CLIInstallStatus: Equatable, Sendable {
    case installed(linkPath: String, targetPath: String)
    case pointingElsewhere(linkPath: String, currentTarget: String)
    case conflictFile(path: String)
    case notInstalled(preferredLinkPath: String, requiresAdmin: Bool)

    public var isInstalled: Bool {
        if case .installed = self { return true }
        return false
    }

    public var activeLinkPath: String? {
        switch self {
        case .installed(let p, _), .pointingElsewhere(let p, _):
            return p
        case .conflictFile, .notInstalled:
            return nil
        }
    }
}

public struct CLIInstallPlan: Equatable, Sendable {
    public let linkPath: String
    public let targetPath: String
    public let requiresAdmin: Bool

    public init(linkPath: String, targetPath: String, requiresAdmin: Bool) {
        self.linkPath = linkPath
        self.targetPath = targetPath
        self.requiresAdmin = requiresAdmin
    }

    public var installShellCommand: String {
        let dir = (linkPath as NSString).deletingLastPathComponent
        return "/bin/mkdir -p \(ShellQuote.quote(dir)) && /bin/ln -sf \(ShellQuote.quote(targetPath)) \(ShellQuote.quote(linkPath))"
    }
}

public struct CLIUninstallPlan: Equatable, Sendable {
    public let linkPath: String
    public let requiresAdmin: Bool

    public init(linkPath: String, requiresAdmin: Bool) {
        self.linkPath = linkPath
        self.requiresAdmin = requiresAdmin
    }

    public var uninstallShellCommand: String {
        "/bin/rm -f \(ShellQuote.quote(linkPath))"
    }
}

public enum CLIAutoInstallDecision: Equatable, Sendable {
    public enum SkipReason: Equatable, Sendable {
        case userOptedOut
        case notPermanentAppBundle
        case conflictFile(path: String)
        case foreignSymlink(linkPath: String, currentTarget: String)
    }

    case alreadyInstalled(linkPath: String)
    case installSilently(CLIInstallPlan)
    case needsAdminOffer(CLIInstallPlan)
    case skip(SkipReason)
}

/// Pure, testable inspection and planning for exposing the bundled `pharos` CLI into PATH.
public enum CLIInstallPolicy {
    public static var defaultCandidateDirectories: [String] {
        CLIInstallArchitecture.current.defaultCandidateDirectories
    }

    public static func defaultCandidateDirectories(for architecture: CLIInstallArchitecture) -> [String] {
        architecture.defaultCandidateDirectories
    }

    public static func candidateLinkPaths(
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos"
    ) -> [String] {
        candidateDirectories.map { WorkspaceMatcher.normalize($0) + "/" + commandName }
    }

    public static func resolvePath(_ rawPath: String) -> String {
        let resolved = URL(fileURLWithPath: rawPath).resolvingSymlinksInPath().path
        return WorkspaceMatcher.normalize(resolved)
    }

    /// Returns true only when `bundlePath` is a permanently installed `.app` under
    /// `/Applications` or `~/Applications` (never inside a mounted DMG `/Volumes/...`,
    /// Gatekeeper AppTranslocation, `Downloads`, or `.build/`).
    public static func isPermanentAppBundlePath(
        _ bundlePath: String,
        homeDirectory: String = NSHomeDirectory()
    ) -> Bool {
        let normalized = WorkspaceMatcher.normalize(bundlePath)
        guard normalized.hasSuffix(".app") else { return false }
        if normalized.hasPrefix("/Volumes/") || normalized.contains("/AppTranslocation/") {
            return false
        }
        let userApps = WorkspaceMatcher.normalize(homeDirectory) + "/Applications/"
        return normalized.hasPrefix("/Applications/") || normalized.hasPrefix(userApps)
    }

    /// True if a symlink target clearly belongs to a Pharos binary (or is a dangling `pharos` link).
    public static func isAutoRepairablePharosTarget(
        _ rawTarget: String,
        linkPath: String,
        fileManager: FileManager = .default
    ) -> Bool {
        let trimmed = rawTarget.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        let lower = trimmed.lowercased()
        guard lower == "pharos" || lower.hasSuffix("/pharos") else { return false }

        if lower.contains(".app/contents/macos/pharos")
            || lower.contains("/caskroom/pharos/")
            || lower.contains("/.build/") {
            return true
        }

        let expanded: String
        if trimmed.hasPrefix("/") {
            expanded = trimmed
        } else {
            expanded = (linkPath as NSString).deletingLastPathComponent + "/" + trimmed
        }
        // Dangling symlink whose command name is `pharos` is safe to repair.
        return !fileManager.fileExists(atPath: expanded)
    }

    public static func inspect(
        executablePath: String,
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos",
        fileManager: FileManager = .default
    ) -> CLIInstallStatus {
        let resolvedExe = resolvePath(executablePath)
        let links = candidateLinkPaths(candidateDirectories: candidateDirectories, commandName: commandName)

        var firstMismatch: CLIInstallStatus?
        for linkPath in links {
            var st = stat()
            guard lstat(linkPath, &st) == 0 else { continue }

            if (st.st_mode & S_IFMT) == S_IFLNK {
                let rawDest = (try? fileManager.destinationOfSymbolicLink(atPath: linkPath)) ?? ""
                let expandedDest: String
                if rawDest.hasPrefix("/") {
                    expandedDest = rawDest
                } else {
                    let parent = (linkPath as NSString).deletingLastPathComponent
                    expandedDest = parent + "/" + rawDest
                }
                let resolvedDest = resolvePath(expandedDest)
                if resolvedDest == resolvedExe {
                    return .installed(linkPath: linkPath, targetPath: resolvedExe)
                }
                if firstMismatch == nil {
                    firstMismatch = .pointingElsewhere(linkPath: linkPath, currentTarget: rawDest)
                }
            } else if firstMismatch == nil {
                firstMismatch = .conflictFile(path: linkPath)
            }
        }

        if let firstMismatch {
            return firstMismatch
        }

        let (preferredDir, requiresAdmin) = chooseInstallDirectory(
            candidateDirectories: candidateDirectories,
            fileManager: fileManager
        )
        return .notInstalled(
            preferredLinkPath: preferredDir + "/" + commandName,
            requiresAdmin: requiresAdmin
        )
    }

    /// Evaluates what automatic launch-time CLI setup should do for both Intel and Apple Silicon.
    /// - Silently installs or repairs without password whenever a candidate PATH directory is user-writable.
    /// - Never triggers an unsolicited admin dialog on launch; returns `.needsAdminOffer` instead so the UI
    ///   can show a one-time dismissible install prompt.
    /// - Respects user opt-out (after manual uninstall) and refuses non-permanent bundle locations.
    public static func autoInstallDecision(
        bundlePath: String,
        executablePath: String,
        userOptedOut: Bool,
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos",
        homeDirectory: String = NSHomeDirectory(),
        fileManager: FileManager = .default
    ) -> CLIAutoInstallDecision {
        if userOptedOut {
            return .skip(.userOptedOut)
        }
        guard isPermanentAppBundlePath(bundlePath, homeDirectory: homeDirectory) else {
            return .skip(.notPermanentAppBundle)
        }

        let resolvedExe = resolvePath(executablePath)
        let status = inspect(
            executablePath: resolvedExe,
            candidateDirectories: candidateDirectories,
            commandName: commandName,
            fileManager: fileManager
        )

        switch status {
        case .installed(let linkPath, _):
            return .alreadyInstalled(linkPath: linkPath)

        case .conflictFile(let path):
            return .skip(.conflictFile(path: path))

        case .notInstalled(let preferredLinkPath, let requiresAdmin):
            let plan = CLIInstallPlan(
                linkPath: preferredLinkPath,
                targetPath: resolvedExe,
                requiresAdmin: requiresAdmin
            )
            return requiresAdmin ? .needsAdminOffer(plan) : .installSilently(plan)

        case .pointingElsewhere(let linkPath, let currentTarget):
            guard isAutoRepairablePharosTarget(currentTarget, linkPath: linkPath, fileManager: fileManager) else {
                return .skip(.foreignSymlink(linkPath: linkPath, currentTarget: currentTarget))
            }

            let linkParent = (linkPath as NSString).deletingLastPathComponent
            if isDirectoryWritable(linkParent, fileManager: fileManager) {
                let plan = CLIInstallPlan(linkPath: linkPath, targetPath: resolvedExe, requiresAdmin: false)
                return .installSilently(plan)
            }

            // If an earlier higher-priority PATH directory is writable (e.g. /opt/homebrew/bin on Apple Silicon
            // while /usr/local/bin/pharos is stale & root-owned), install silently in the higher-priority dir.
            let normalizedDirs = candidateDirectories.map(WorkspaceMatcher.normalize)
            for dir in normalizedDirs {
                if dir == WorkspaceMatcher.normalize(linkParent) { break }
                if fileManager.fileExists(atPath: dir), fileManager.isWritableFile(atPath: dir) {
                    let plan = CLIInstallPlan(
                        linkPath: dir + "/" + commandName,
                        targetPath: resolvedExe,
                        requiresAdmin: false
                    )
                    return .installSilently(plan)
                }
            }

            let plan = CLIInstallPlan(linkPath: linkPath, targetPath: resolvedExe, requiresAdmin: true)
            return .needsAdminOffer(plan)
        }
    }

    public static func installPlan(
        executablePath: String,
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos",
        fileManager: FileManager = .default
    ) -> CLIInstallPlan? {
        let resolvedExe = resolvePath(executablePath)
        let status = inspect(
            executablePath: resolvedExe,
            candidateDirectories: candidateDirectories,
            commandName: commandName,
            fileManager: fileManager
        )

        let linkPath: String
        switch status {
        case .installed(let p, _), .pointingElsewhere(let p, _):
            linkPath = p
        case .notInstalled(let p, _):
            linkPath = p
        case .conflictFile:
            return nil
        }

        let parent = (linkPath as NSString).deletingLastPathComponent
        let requiresAdmin = !isDirectoryWritable(parent, fileManager: fileManager)
        return CLIInstallPlan(linkPath: linkPath, targetPath: resolvedExe, requiresAdmin: requiresAdmin)
    }

    public static func uninstallPlan(
        executablePath: String,
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos",
        fileManager: FileManager = .default
    ) -> CLIUninstallPlan? {
        let links = candidateLinkPaths(candidateDirectories: candidateDirectories, commandName: commandName)
        for linkPath in links {
            var st = stat()
            guard lstat(linkPath, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK else { continue }
            let dest = (try? fileManager.destinationOfSymbolicLink(atPath: linkPath)) ?? ""
            let lower = dest.lowercased()
            // Only remove symlinks that actually point to a Pharos binary.
            guard lower.hasSuffix("/pharos") || lower == "pharos" else { continue }
            let parent = (linkPath as NSString).deletingLastPathComponent
            let requiresAdmin = !isDirectoryWritable(parent, fileManager: fileManager)
            return CLIUninstallPlan(linkPath: linkPath, requiresAdmin: requiresAdmin)
        }
        return nil
    }

    public static func installDirectly(_ plan: CLIInstallPlan, fileManager: FileManager = .default) throws {
        let parent = (plan.linkPath as NSString).deletingLastPathComponent
        if !fileManager.fileExists(atPath: parent) {
            try fileManager.createDirectory(atPath: parent, withIntermediateDirectories: true)
        }
        var st = stat()
        if lstat(plan.linkPath, &st) == 0 {
            try fileManager.removeItem(atPath: plan.linkPath)
        }
        try fileManager.createSymbolicLink(atPath: plan.linkPath, withDestinationPath: plan.targetPath)
    }

    public static func uninstallDirectly(_ plan: CLIUninstallPlan, fileManager: FileManager = .default) throws {
        var st = stat()
        guard lstat(plan.linkPath, &st) == 0, (st.st_mode & S_IFMT) == S_IFLNK else { return }
        try fileManager.removeItem(atPath: plan.linkPath)
    }

    /// Resolves `CFBundleShortVersionString` even when invoked via a symlink or bare command name in PATH.
    public static func resolveBundleVersion(
        executableArgument: String?,
        mainBundle: Bundle = .main
    ) -> String {
        if let v = mainBundle.infoDictionary?["CFBundleShortVersionString"] as? String, !v.isEmpty {
            return v
        }
        var candidates: [URL] = []
        if let arg = executableArgument, !arg.isEmpty {
            candidates.append(URL(fileURLWithPath: arg))
        }
        if let bundleExe = mainBundle.executableURL {
            candidates.append(bundleExe)
        }
        for candidate in candidates {
            if let v = versionFromExecutableURL(candidate) {
                return v
            }
        }
        return "dev"
    }

    private static func versionFromExecutableURL(_ executableURL: URL) -> String? {
        let exeURL = executableURL.resolvingSymlinksInPath()
        // Expected layout: Pharos.app/Contents/MacOS/Pharos -> Pharos.app
        let contentsURL = exeURL.deletingLastPathComponent().deletingLastPathComponent()
        let appBundleURL = contentsURL.deletingLastPathComponent()
        if let appBundle = Bundle(url: appBundleURL),
           let v = appBundle.infoDictionary?["CFBundleShortVersionString"] as? String,
           !v.isEmpty {
            return v
        }
        let plistURL = contentsURL.appendingPathComponent("Info.plist")
        if let dict = NSDictionary(contentsOf: plistURL),
           let v = dict["CFBundleShortVersionString"] as? String,
           !v.isEmpty {
            return v
        }
        return nil
    }

    // MARK: - Private

    private static func chooseInstallDirectory(
        candidateDirectories: [String],
        fileManager: FileManager
    ) -> (directory: String, requiresAdmin: Bool) {
        let normalized = candidateDirectories.map(WorkspaceMatcher.normalize)
        for dir in normalized {
            if fileManager.fileExists(atPath: dir), fileManager.isWritableFile(atPath: dir) {
                return (dir, false)
            }
        }
        for dir in normalized {
            if isDirectoryWritable(dir, fileManager: fileManager) {
                return (dir, false)
            }
        }
        let fallback = normalized.last ?? "/usr/local/bin"
        return (fallback, true)
    }

    private static func isDirectoryWritable(_ dir: String, fileManager: FileManager) -> Bool {
        if fileManager.fileExists(atPath: dir) {
            return fileManager.isWritableFile(atPath: dir)
        }
        let parent = (dir as NSString).deletingLastPathComponent
        return !parent.isEmpty && fileManager.fileExists(atPath: parent) && fileManager.isWritableFile(atPath: parent)
    }
}
