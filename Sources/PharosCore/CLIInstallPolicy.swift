import Darwin
import Foundation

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

/// Pure, testable inspection and planning for exposing the bundled `pharos` CLI into PATH.
public enum CLIInstallPolicy {
    public static let defaultCandidateDirectories = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
    ]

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

    public static func inspect(
        executablePath: String,
        candidateDirectories: [String] = defaultCandidateDirectories,
        commandName: String = "pharos",
        fileManager: FileManager = .default
    ) -> CLIInstallStatus {
        let resolvedExe = resolvePath(executablePath)
        let links = candidateLinkPaths(candidateDirectories: candidateDirectories, commandName: commandName)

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
                return .pointingElsewhere(linkPath: linkPath, currentTarget: rawDest)
            }
            return .conflictFile(path: linkPath)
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
