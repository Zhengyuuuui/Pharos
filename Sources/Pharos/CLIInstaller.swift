import AppKit
import Foundation
import PharosCore

@MainActor
final class CLIInstaller: ObservableObject {
    static let shared = CLIInstaller()

    private static let optOutKey = "pharos.cliAutoInstallOptOut"
    private static let adminOfferDismissedKey = "pharos.cliAdminOfferDismissed"

    @Published private(set) var status: CLIInstallStatus = .notInstalled(
        preferredLinkPath: (CLIInstallPolicy.defaultCandidateDirectories.first ?? "/usr/local/bin") + "/pharos",
        requiresAdmin: false
    )
    @Published var feedbackMessage: String?
    @Published var feedbackIsError = false
    @Published private(set) var busy = false
    /// Populated once when launch-time auto-install silently creates or repairs the CLI symlink.
    @Published private(set) var autoInstallSuccessPath: String?
    /// Populated once on launch when the target PATH directory requires admin privileges (e.g. fresh Mac without Homebrew).
    @Published private(set) var pendingAdminOffer: CLIInstallPlan?

    private var didRunLaunchAutoInstall = false

    private init() {
        refresh()
    }

    static var isAutoInstallOptedOut: Bool {
        UserDefaults.standard.bool(forKey: optOutKey)
    }

    var currentBundlePath: String {
        Bundle.main.bundlePath
    }

    var currentExecutablePath: String {
        Bundle.main.executablePath ?? CLIInstallPolicy.resolvePath(CommandLine.arguments.first ?? "/Applications/Pharos.app/Contents/MacOS/Pharos")
    }

    var isRunningFromDMGVolume: Bool {
        currentBundlePath.hasPrefix("/Volumes/") || currentBundlePath.contains("/AppTranslocation/")
    }

    var isDemoBundle: Bool {
        Bundle.main.bundleIdentifier == "local.pharos.demo"
    }

    func refresh() {
        status = CLIInstallPolicy.inspect(executablePath: currentExecutablePath)
        if status.isInstalled {
            pendingAdminOffer = nil
        }
    }

    /// Runs once on normal app launch after a Release `.dmg` drag-install or In-App Update.
    /// - On Apple Silicon with Homebrew (`/opt/homebrew/bin`) or Intel/Apple Silicon with writable `/usr/local/bin`:
    ///   silently installs or repairs the `pharos` symlink with zero password prompt.
    /// - On a fresh Mac where `/usr/local/bin` requires admin privileges:
    ///   never pops up an unsolicited password prompt; surfaces a one-time dismissible floating offer pill instead.
    /// - Respects manual uninstall (`optOutKey`) and skips DMG / AppTranslocation / dev `.build` runs.
    func performLaunchAutoInstallIfNeeded() {
        guard !didRunLaunchAutoInstall, !isDemoBundle else { return }
        didRunLaunchAutoInstall = true

        let decision = CLIInstallPolicy.autoInstallDecision(
            bundlePath: currentBundlePath,
            executablePath: currentExecutablePath,
            userOptedOut: Self.isAutoInstallOptedOut
        )

        switch decision {
        case .alreadyInstalled:
            refresh()

        case .installSilently(let plan):
            do {
                try CLIInstallPolicy.installDirectly(plan)
                refresh()
                pendingAdminOffer = nil
                if status.isInstalled {
                    autoInstallSuccessPath = plan.linkPath
                }
            } catch {
                // Silent auto-install never interrupts launch; user can still inspect or retry in Settings.
                refresh()
            }

        case .needsAdminOffer(let plan):
            refresh()
            if !UserDefaults.standard.bool(forKey: Self.adminOfferDismissedKey) {
                pendingAdminOffer = plan
            }

        case .skip:
            refresh()
            pendingAdminOffer = nil
        }
    }

    func dismissAutoInstallNotice() {
        autoInstallSuccessPath = nil
    }

    func dismissAdminOffer() {
        pendingAdminOffer = nil
        UserDefaults.standard.set(true, forKey: Self.adminOfferDismissedKey)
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

        // Explicit user installation re-enables future auto-repair across updates.
        UserDefaults.standard.set(false, forKey: Self.optOutKey)
        UserDefaults.standard.set(false, forKey: Self.adminOfferDismissedKey)
        pendingAdminOffer = nil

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
                self.autoInstallSuccessPath = plan.linkPath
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

        // Remember explicit uninstall so future launches never silently reinstall behind the user's back.
        UserDefaults.standard.set(true, forKey: Self.optOutKey)
        pendingAdminOffer = nil
        autoInstallSuccessPath = nil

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
