import AppKit
import Foundation
import PharosCore

@MainActor
final class CLIInstaller: ObservableObject {
    static let shared = CLIInstaller()

    @Published private(set) var status: CLIInstallStatus = .notInstalled(preferredLinkPath: "/opt/homebrew/bin/pharos", requiresAdmin: false)
    @Published var feedbackMessage: String?
    @Published var feedbackIsError = false
    @Published private(set) var busy = false

    private init() {
        refresh()
    }

    var currentExecutablePath: String {
        Bundle.main.executablePath ?? CLIInstallPolicy.resolvePath(CommandLine.arguments.first ?? "/Applications/Pharos.app/Contents/MacOS/Pharos")
    }

    var isRunningFromDMGVolume: Bool {
        Bundle.main.bundlePath.hasPrefix("/Volumes/")
    }

    func refresh() {
        status = CLIInstallPolicy.inspect(executablePath: currentExecutablePath)
    }

    func install() {
        let l10n = L10n.shared
        guard !busy else { return }
        if isRunningFromDMGVolume {
            feedbackIsError = true
            feedbackMessage = l10n.cliMoveToApplicationsFirst
            return
        }
        guard let plan = CLIInstallPolicy.installPlan(executablePath: currentExecutablePath) else {
            refresh()
            feedbackIsError = true
            feedbackMessage = l10n.cliConflictBlocked
            return
        }

        busy = true
        feedbackMessage = nil
        feedbackIsError = false

        if !plan.requiresAdmin {
            do {
                try CLIInstallPolicy.installDirectly(plan)
                refresh()
                feedbackIsError = false
                feedbackMessage = l10n.cliInstallSuccess(plan.linkPath)
            } catch {
                feedbackIsError = true
                feedbackMessage = l10n.cliOperationFailed(error.localizedDescription)
            }
            busy = false
            return
        }

        let script = plan.installShellCommand
        let prompt = l10n.cliAdminPrompt
        Task { [weak self] in
            let err = await Self.runPrivilegedShell(script, prompt: prompt)
            guard let self else { return }
            self.busy = false
            self.refresh()
            if let err {
                self.feedbackIsError = true
                self.feedbackMessage = l10n.cliOperationFailed(err)
            } else if self.status.isInstalled {
                self.feedbackIsError = false
                self.feedbackMessage = l10n.cliInstallSuccess(plan.linkPath)
            }
        }
    }

    func uninstall() {
        let l10n = L10n.shared
        guard !busy else { return }
        guard let plan = CLIInstallPolicy.uninstallPlan(executablePath: currentExecutablePath) else {
            refresh()
            return
        }

        busy = true
        feedbackMessage = nil
        feedbackIsError = false

        if !plan.requiresAdmin {
            do {
                try CLIInstallPolicy.uninstallDirectly(plan)
                refresh()
                feedbackIsError = false
                feedbackMessage = l10n.cliUninstallSuccess(plan.linkPath)
            } catch {
                feedbackIsError = true
                feedbackMessage = l10n.cliOperationFailed(error.localizedDescription)
            }
            busy = false
            return
        }

        let script = plan.uninstallShellCommand
        let prompt = l10n.cliAdminPrompt
        Task { [weak self] in
            let err = await Self.runPrivilegedShell(script, prompt: prompt)
            guard let self else { return }
            self.busy = false
            self.refresh()
            if let err {
                self.feedbackIsError = true
                self.feedbackMessage = l10n.cliOperationFailed(err)
            } else {
                self.feedbackIsError = false
                self.feedbackMessage = l10n.cliUninstallSuccess(plan.linkPath)
            }
        }
    }

    func copyManualCommand() {
        let cmd = CLIInstallPolicy.installPlan(executablePath: currentExecutablePath)?.installShellCommand
            ?? "/bin/ln -sf \(ShellQuote.quote(currentExecutablePath)) /usr/local/bin/pharos"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(cmd, forType: .string)
        feedbackIsError = false
        feedbackMessage = L10n.shared.cliManualCommandCopied
    }

    private static func runPrivilegedShell(_ script: String, prompt: String) async -> String? {
        let escaped = script
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let escapedPrompt = prompt.replacingOccurrences(of: "\"", with: "\\\"")
        let source = "do shell script \"\(escaped)\" with prompt \"\(escapedPrompt)\" with administrator privileges"

        return await Task.detached(priority: .userInitiated) {
            var errorInfo: NSDictionary?
            let ok = NSAppleScript(source: source)?.executeAndReturnError(&errorInfo) != nil
            let code = errorInfo?[NSAppleScript.errorNumber] as? Int
            if ok || code == -128 {
                return nil
            }
            return (errorInfo?[NSAppleScript.errorMessage] as? String) ?? "error \(code ?? 0)"
        }.value
    }
}
