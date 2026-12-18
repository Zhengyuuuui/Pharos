import Foundation
import ServiceManagement

/// Cross-OS login item manager: `SMAppService.mainApp` on macOS 13+ and a user LaunchAgent plist on macOS 12.
enum LoginItemCompat {
    private static let launchAgentLabel = "local.pharos.login"

    private static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(launchAgentLabel).plist")
    }

    static var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return FileManager.default.fileExists(atPath: launchAgentURL.path)
    }

    static func setEnabled(_ enabled: Bool) throws {
        if #available(macOS 13.0, *) {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return
        }

        let fm = FileManager.default
        if enabled {
            let dir = launchAgentURL.deletingLastPathComponent()
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            let appPath = Bundle.main.bundlePath
            let plist: [String: Any] = [
                "Label": launchAgentLabel,
                "ProgramArguments": ["/usr/bin/open", "-a", appPath],
                "RunAtLoad": true,
            ]
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: launchAgentURL, options: .atomic)
        } else if fm.fileExists(atPath: launchAgentURL.path) {
            try fm.removeItem(at: launchAgentURL)
        }
    }

    static func disableQuietly() {
        try? setEnabled(false)
    }
}
