import PharosCore
import SwiftUI

/// Settings → Browsers: which Chromium browsers are installed, which appear on
/// the instances page, and which one "New Instance" uses.
struct BrowserSettingsForm: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var chrome = ChromeStore.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(l10n.browsersSettings).font(PharosFont.rowLabel)

            VStack(spacing: 0) {
                ForEach(Array(ChromiumBrowser.allCases.enumerated()), id: \.element) { index, b in
                    if index > 0 {
                        PharosListDivider()
                    }
                    row(b)
                }
            }

            if chrome.installedBrowsers.count > 1 {
                Picker(l10n.defaultBrowserForNew, selection: $chrome.defaultBrowser) {
                    ForEach(chrome.installedBrowsers, id: \.self) { Text($0.appName).tag($0) }
                }
                .font(PharosFont.body)
                .fixedSize()
            }

            Text(l10n.browsersSettingsHint)
                .font(PharosFont.caption)
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func row(_ b: ChromiumBrowser) -> some View {
        let installed = chrome.isInstalled(b)
        let running = store.chrome.filter { $0.config.browser == b }.count
        let saved = chrome.presets.filter { $0.config.browser == b }.count
        return HStack(spacing: 8) {
            Toggle(isOn: Binding(get: { chrome.isVisible(b) }, set: { chrome.setVisible(b, $0) })) { EmptyView() }
                .toggleStyle(.checkbox)
                .labelsHidden()
                .help(l10n.showInList)
            VStack(alignment: .leading, spacing: 1) {
                Text(b.appName).font(PharosFont.rowLabel)
                    .foregroundStyle(installed ? .primary : .secondary)
                Text(b.defaultUserDataDir.replacingOccurrences(of: NSHomeDirectory(), with: "~"))
                    .font(PharosFont.technical)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if installed {
                if running > 0 {
                    Text(l10n.runningCount(running)).font(PharosFont.caption).foregroundStyle(.green)
                }
                if saved > 0 {
                    Text(l10n.presetCount(saved)).font(PharosFont.caption).foregroundStyle(.secondary)
                }
                IconButton(systemImage: "folder", help: l10n.revealProfiles) { chrome.revealDefaultProfile(b) }
            } else {
                Text(l10n.notInstalled).font(PharosFont.caption).foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
    }
}

/// Main-window-only settings: terminal, menu bar text, shortcut, notifications, backup.
struct ExtraSettingsForm: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var menuBar = MenuBarSettings.shared
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var packageStore = PackageStore.shared
    @ObservedObject private var agentStore = AgentChatStore.shared
    @State private var backupMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker(l10n.terminalTitle, selection: $workspaces.terminal) {
                ForEach(TerminalApp.allCases, id: \.self) { t in
                    Text(workspaces.isInstalled(t) ? t.displayName : "\(t.displayName) (\(l10n.notInstalled))")
                        .tag(t)
                }
            }
            .font(.system(size: 12))

            PharosSettingRow(title: l10n.menuBarComposerTitle, systemImage: "menubar.rectangle") {
                Button(l10n.customizeTitle) {
                    WindowRouter.shared.request = .customize
                }
                .font(.system(size: 11))
            }

            VStack(alignment: .leading, spacing: 3) {
                Picker(l10n.agentEditorLayoutTitle, selection: $agentStore.editorLayout) {
                    ForEach(AgentEditorLayout.allCases) { Text(l10n.agentEditorLayoutOption($0)).tag($0) }
                }
                .font(.system(size: 12))
                Text(l10n.agentEditorLayoutHint)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.packageSettingsTitle).font(.system(size: 12, weight: .semibold))
                Picker(l10n.projectDepsDisplayMode, selection: $packageStore.projectDepsDisplayMode) {
                    ForEach(PackageDepsDisplayMode.allCases) { mode in
                        Text(l10n.projectDepsDisplayModeOption(mode)).tag(mode)
                    }
                }
                .font(.system(size: 12))
                Text(l10n.projectDepsDisplayModeHint)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text(l10n.notificationsTitle).font(.system(size: 12, weight: .semibold))
                Toggle(l10n.notifyMemory, isOn: $notifier.memory).font(.system(size: 12))
                Toggle(l10n.notifyDisk, isOn: $notifier.disk).font(.system(size: 12))
                Toggle(l10n.notifyFavoriteExit, isOn: $notifier.favoriteExit).font(.system(size: 12))
                if notifier.denied && notifier.anyEnabled {
                    Text(l10n.notificationsDenied).font(.system(size: 10)).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .onAppear { notifier.refreshAuthorization() }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.backupTitle).font(.system(size: 12, weight: .semibold))
                HStack {
                    Button(l10n.exportSettings) { backupMessage = BackupActions.export() ?? backupMessage }
                    Button(l10n.importSettings) { backupMessage = BackupActions.importFile() ?? backupMessage }
                }
                .controlSize(.small)
                Text(l10n.backupHint).font(.system(size: 10)).foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
                if let backupMessage {
                    Text(backupMessage).font(.system(size: 10)).foregroundStyle(.secondary).textSelection(.enabled)
                }
            }
        }
    }
}


/// Shared settings controls, used by both the popover and the main window.
struct SettingsForm: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    @AppStorage("pharos.gauge3DAcceleration") private var gauge3DAcceleration: Bool = true
    @AppStorage("pharos.popoverGaussianBlur") private var popoverGaussianBlur: Bool = true
    @AppStorage("pharos.trafficLightGlassTransparency") private var trafficLightGlassTransparency: Double = 0.75
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var launchAtLogin = LoginItemCompat.isEnabled
    @State private var loginError: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker(l10n.languageTitle, selection: $l10n.language) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.displayName).tag(lang)
                }
            }
            .font(.system(size: 12))

            Picker(l10n.refreshEvery, selection: $store.refreshSeconds) {
                ForEach([2, 5, 10, 30], id: \.self) { s in
                    Text(l10n.seconds(s)).tag(s)
                }
            }
            .font(.system(size: 12))

            VStack(alignment: .leading, spacing: 3) {
                Toggle(l10n.showSystem, isOn: $store.showSystem)
                    .font(.system(size: 12))
                Text(l10n.showSystemHint)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(l10n.motionPerformanceMode)
                    .font(.system(size: 12))
                Picker("", selection: $gauge3DAcceleration) {
                    Text(l10n.motionModeSmooth).tag(true)
                    Text(l10n.motionModeBalanced).tag(false)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: .infinity)
                .disabled(systemReduceMotion)

                if systemReduceMotion {
                    Text(l10n.systemReduceMotionNotice)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if gauge3DAcceleration {
                    Text(l10n.gauge3DAccelerationNotice)
                        .font(.system(size: 10))
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(l10n.gaugeReducedMotionNotice)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Toggle(l10n.popoverGaussianBlur, isOn: $popoverGaussianBlur)
                    .font(.system(size: 12))
                    .disabled(systemReduceMotion)
                Text(l10n.popoverGaussianBlurHint)
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Toggle(l10n.launchAtLogin, isOn: $launchAtLogin)
                .font(.system(size: 12))
                .onValueChange(of: launchAtLogin) { enabled in
                    do {
                        try LoginItemCompat.setEnabled(enabled)
                        loginError = nil
                    } catch {
                        loginError = l10n.loginError
                        launchAtLogin = LoginItemCompat.isEnabled
                    }
                }

            if let loginError {
                Text(loginError)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject private var l10n = L10n.shared
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { isPresented = false }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left").font(.system(size: 10, weight: .semibold))
                        Text(l10n.back)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(RowButtonStyle())
                Spacer()
                Text(l10n.settings)
                    .font(.system(size: 13, weight: .bold))
                Spacer()
                Color.clear.frame(width: 50, height: 1)
            }

            SettingsForm()
                .padding(.horizontal, 4)

            Text(l10n.dataNotice)
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Modern Main Settings View (Target App Inspired)

struct MainSettingsView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var menuBar = MenuBarSettings.shared
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var packageStore = PackageStore.shared
    @ObservedObject private var agentStore = AgentChatStore.shared
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var updateStore = UpdateStore.shared
    @ObservedObject private var fanStore = FanStore.shared
    @ObservedObject private var battery = BatteryStore.shared
    @ObservedObject private var cliInstaller = CLIInstaller.shared

    @AppStorage("pharos.gauge3DAcceleration") private var gauge3DAcceleration: Bool = true
    @AppStorage("pharos.popoverGaussianBlur") private var popoverGaussianBlur: Bool = true
    @AppStorage("pharos.trafficLightGlassTransparency") private var trafficLightGlassTransparency: Double = 0.75
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    @State private var launchAtLogin = LoginItemCompat.isEnabled
    @State private var loginError: String? = nil
    @State private var backupMessage: String? = nil
    @State private var showResetAlert = false
    @State private var showReleaseNotesSheet = false
    @State private var scrubbingMemoryThreshold: Int? = nil
    @State private var scrubbingBloatThreshold: Int? = nil
    @State private var scrubbingThermalThreshold: Int? = nil
    @State private var scrubbingDiskThreshold: Int? = nil
    @State private var scrubbingWatchdogAlertMem: Int? = nil
    @State private var scrubbingWatchdogAlertCPU: Int? = nil
    @State private var scrubbingWatchdogKillMem: Int? = nil
    @State private var scrubbingWatchdogKillCPU: Int? = nil
    @State private var scrubbingWatchdogTicks: Int? = nil

    var body: some View {
        PharosPage {
            PharosPageHeader(title: l10n.settings)
        } content: {
            // 1. Quick Actions (Rabbit / Hare icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SettingsSectionHeader(title: l10n.quickActions, systemImage: "hare.fill")
                PharosCard(padding: 14) {
                    VStack(spacing: 12) {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 10) {
                            CapsuleActionButton(title: l10n.refreshNow, systemImage: "arrow.clockwise") {
                                Task { await store.refresh() }
                            }
                            CapsuleActionButton(title: l10n.exportSettings, systemImage: "square.and.arrow.up") {
                                backupMessage = BackupActions.export() ?? backupMessage
                            }
                            CapsuleActionButton(title: l10n.importSettings, systemImage: "square.and.arrow.down") {
                                backupMessage = BackupActions.importFile() ?? backupMessage
                            }
                            CapsuleActionButton(title: l10n.onboardingReplay, systemImage: "sparkles") {
                                // The controller closes the main window first; defer so this button's own
                                // view tree isn't torn down mid-action.
                                DispatchQueue.main.async {
                                    OnboardingWindowController.shared.show(store: store, isReplay: true)
                                }
                            }
                            CapsuleActionButton(title: l10n.resetAllSettings, systemImage: "arrow.counterclockwise", isDestructive: true) {
                                showResetAlert = true
                            }
                        }

                        if let backupMessage {
                            PharosBanner(kind: .info, text: backupMessage)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                }
            }

            // 2. License & About / Software Update
            aboutAndSoftwareUpdatesSection

            // 3. General & System (Gearshape icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SettingsSectionHeader(title: l10n.generalSettings, systemImage: "gearshape.fill")
                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        // Launch at Login
                        PharosSettingRow(
                            title: l10n.launchAtLogin,
                            systemImage: "play.circle",
                            help: l10n.launchAtLoginHelp
                        ) {
                            Toggle("", isOn: $launchAtLogin)
                                .labelsHidden()
                                .onValueChange(of: launchAtLogin) { enabled in
                                    do {
                                        try LoginItemCompat.setEnabled(enabled)
                                        loginError = nil
                                    } catch {
                                        loginError = l10n.loginError
                                        launchAtLogin = LoginItemCompat.isEnabled
                                    }
                                }
                        }

                        if let loginError {
                            PharosBanner(kind: .warning, text: loginError)
                        }

                        PharosListDivider()

                        // Language
                        PharosSettingRow(title: l10n.languageTitle, systemImage: "globe") {
                            Picker("", selection: $l10n.language) {
                                ForEach(AppLanguage.allCases) { lang in
                                    Text(lang.displayName).tag(lang)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                        }

                        PharosListDivider()

                        // Refresh Interval
                        PharosSettingRow(title: l10n.refreshEvery, systemImage: "arrow.clockwise") {
                            Picker("", selection: $store.refreshSeconds) {
                                ForEach([2, 5, 10, 30], id: \.self) { s in
                                    Text(l10n.seconds(s)).tag(s)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 140)
                        }

                        PharosListDivider()

                        // Show system processes
                        PharosSettingRow(
                            title: l10n.showSystem,
                            systemImage: "cpu",
                            caption: l10n.showSystemHint
                        ) {
                            Toggle("", isOn: $store.showSystem)
                                .labelsHidden()
                        }

                        PharosListDivider()

                        // Terminal CLI (`pharos`)
                        PharosSettingRow(
                            title: l10n.cliCommandTitle,
                            systemImage: "terminal",
                            caption: cliStatusCaption
                        ) {
                            HStack(spacing: PharosSpacing.xs) {
                                switch cliInstaller.status {
                                case .installed:
                                    Button(l10n.cliRemoveButton) {
                                        cliInstaller.uninstall()
                                    }
                                    .buttonStyle(.pharos)
                                    .controlSize(.small)
                                    .disabled(cliInstaller.busy)
                                case .pointingElsewhere:
                                    Button(l10n.cliUpdateButton) {
                                        cliInstaller.install()
                                    }
                                    .buttonStyle(.pharosPrimary)
                                    .controlSize(.small)
                                    .disabled(cliInstaller.busy)
                                case .conflictFile:
                                    Button(l10n.cliCopyCommandButton) {
                                        cliInstaller.copyManualCommand()
                                    }
                                    .buttonStyle(.pharos)
                                    .controlSize(.small)
                                case .notInstalled:
                                    Button(l10n.cliInstallButton) {
                                        cliInstaller.install()
                                    }
                                    .buttonStyle(.pharosPrimary)
                                    .controlSize(.small)
                                    .disabled(cliInstaller.busy)
                                }
                            }
                        }

                        if let cliMsg = cliInstaller.feedbackMessage {
                            PharosBanner(kind: cliInstaller.feedbackIsError ? .warning : .success, text: cliMsg) {
                                IconButton(systemImage: "xmark", help: l10n.dismiss) {
                                    cliInstaller.feedbackMessage = nil
                                }
                            }
                        }
                    }
                }
                .onAppear { cliInstaller.refresh() }
            }

            // 4. Menu Bar & Visuals (Sparkles icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SettingsSectionHeader(title: l10n.appearanceSettings, systemImage: "sparkles")
                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        // Menu bar composer shortcut
                        PharosSettingRow(
                            title: l10n.menuBarComposerTitle,
                            systemImage: "menubar.rectangle",
                            caption: l10n.menuBarComposerDesc
                        ) {
                            Button(l10n.customizeTitle) {
                                WindowRouter.shared.request = .customize
                            }
                            .buttonStyle(.borderedProminent)
                        }

                        PharosListDivider()

                        // Gauge 3D Acceleration / Motion Mode
                        PharosSettingRow(
                            title: l10n.motionPerformanceMode,
                            systemImage: "gauge.with.needle",
                            caption: systemReduceMotion ? l10n.systemReduceMotionNotice : (gauge3DAcceleration ? l10n.gauge3DAccelerationNotice : l10n.gaugeReducedMotionNotice)
                        ) {
                            Picker("", selection: $gauge3DAcceleration) {
                                Text(l10n.motionModeSmooth).tag(true)
                                Text(l10n.motionModeBalanced).tag(false)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .frame(minWidth: 240, maxWidth: 260)
                            .disabled(systemReduceMotion)
                        }

                        PharosListDivider()

                        // Popover glass blur
                        PharosSettingRow(
                            title: l10n.popoverGaussianBlur,
                            systemImage: "drop.fill",
                            caption: l10n.popoverGaussianBlurHint
                        ) {
                            Toggle("", isOn: $popoverGaussianBlur)
                                .labelsHidden()
                                .disabled(systemReduceMotion)
                        }

                        PharosListDivider()

                        // Traffic lights frosted glass transparency + live top-left preview
                        TrafficLightsGlassSettingSection(transparency: $trafficLightGlassTransparency)
                    }
                }
            }

            // 5. Developer & Workspaces (Terminal icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SettingsSectionHeader(title: l10n.devToolsSettings, systemImage: "terminal.fill")
                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        // Terminal
                        PharosSettingRow(title: l10n.terminalTitle, systemImage: "terminal") {
                            Picker("", selection: $workspaces.terminal) {
                                ForEach(TerminalApp.allCases, id: \.self) { t in
                                    Text(workspaces.isInstalled(t) ? t.displayName : "\(t.displayName) (\(l10n.notInstalled))")
                                        .tag(t)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }

                        PharosListDivider()

                        // AI Chat layout
                        PharosSettingRow(
                            title: l10n.agentEditorLayoutTitle,
                            systemImage: "bubble.left.and.text.bubble.right",
                            caption: l10n.agentEditorLayoutHint
                        ) {
                            Picker("", selection: $agentStore.editorLayout) {
                                ForEach(AgentEditorLayout.allCases) { Text(l10n.agentEditorLayoutOption($0)).tag($0) }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }

                        PharosListDivider()

                        // Package deps display mode
                        PharosSettingRow(
                            title: l10n.projectDepsDisplayMode,
                            systemImage: "shippingbox",
                            caption: l10n.projectDepsDisplayModeHint
                        ) {
                            Picker("", selection: $packageStore.projectDepsDisplayMode) {
                                ForEach(PackageDepsDisplayMode.allCases) { mode in
                                    Text(l10n.projectDepsDisplayModeOption(mode)).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 150)
                        }
                    }
                }
            }

            // 6. Notifications (Bell icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                HStack {
                    SettingsSectionHeader(title: l10n.notificationsTitle, systemImage: "bell.fill")
                    Spacer()
                    HStack(spacing: 8) {
                        Button {
                            notifier.sendTestNotification()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: notifier.testNotificationDelivered ? "checkmark.circle.fill" : "paperplane.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(notifier.testNotificationDelivered ? PharosColor.success : PharosColor.accent)
                                Text(notifier.testNotificationDelivered ? l10n.testNotificationSent : l10n.sendTestNotification)
                                    .font(PharosFont.caption)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(PharosColor.fill))
                            .overlay(Capsule().strokeBorder(PharosColor.separator.opacity(0.3), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)

                        Button {
                            notifier.enableAll()
                        } label: {
                            Text(l10n.enableAllNotifications)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(PharosColor.accent.opacity(0.12)))
                                .overlay(Capsule().strokeBorder(PharosColor.accent.opacity(0.3), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                    }
                }

                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        PharosSettingRow(
                            title: l10n.notifyMemory,
                            systemImage: "memorychip",
                            caption: l10n.notifyMemoryCaption(scrubbingMemoryThreshold ?? notifier.memoryThresholdPercent)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.memoryThresholdPercent },
                                        set: { notifier.memoryThresholdPercent = $0 }
                                    ),
                                    range: 60...95,
                                    majorStep: 5,
                                    unit: "%",
                                    accentColor: PharosColor.accent,
                                    isDisabled: !notifier.memory,
                                    wheelWidth: 74,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingMemoryThreshold = $0 }
                                )

                                Toggle("", isOn: $notifier.memory).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(
                            title: l10n.notifyBloat,
                            systemImage: "exclamationmark.triangle",
                            caption: l10n.notifyBloatCaption(scrubbingBloatThreshold ?? notifier.bloatThresholdMB)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: $notifier.bloatThresholdMB,
                                    range: 200...2000,
                                    step: 100,
                                    majorStep: 500,
                                    unit: " MB",
                                    accentColor: PharosColor.warning,
                                    isDisabled: !notifier.bloat,
                                    wheelWidth: 84,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingBloatThreshold = $0 }
                                )

                                Toggle("", isOn: $notifier.bloat).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(
                            title: l10n.notifyThermal,
                            systemImage: "thermometer.sun",
                            caption: l10n.notifyThermalCaption(scrubbingThermalThreshold ?? notifier.thermalThresholdCelsius)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.thermalThresholdCelsius },
                                        set: { notifier.thermalThresholdCelsius = $0 }
                                    ),
                                    range: 65...105,
                                    majorStep: 5,
                                    unit: "°C",
                                    accentColor: PharosColor.warning,
                                    isDisabled: !notifier.thermal,
                                    wheelWidth: 74,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingThermalThreshold = $0 }
                                )

                                Toggle("", isOn: $notifier.thermal).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(
                            title: l10n.notifyDisk,
                            systemImage: "internaldrive",
                            caption: l10n.notifyDiskCaption(scrubbingDiskThreshold ?? notifier.diskThresholdPercent)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.diskThresholdPercent },
                                        set: { notifier.diskThresholdPercent = $0 }
                                    ),
                                    range: 65...98,
                                    majorStep: 5,
                                    unit: "%",
                                    accentColor: .teal,
                                    isDisabled: !notifier.disk,
                                    wheelWidth: 74,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingDiskThreshold = $0 }
                                )

                                Toggle("", isOn: $notifier.disk).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(title: l10n.notifyFavoriteExit, systemImage: "star") {
                            Toggle("", isOn: $notifier.favoriteExit).labelsHidden()
                        }
                        PharosListDivider()
                        PharosSettingRow(title: l10n.notifyAppUpdate, systemImage: "sparkles") {
                            Toggle("", isOn: $notifier.appUpdate).labelsHidden()
                        }

                        if notifier.memoryThresholdPercent != 85
                            || notifier.bloatThresholdMB != 500
                            || notifier.thermalThresholdCelsius != 85
                            || notifier.diskThresholdPercent != 90 {
                            PharosListDivider()
                            HStack {
                                Spacer()
                                Button {
                                    notifier.memoryThreshold = AlertState.memoryUsedFraction
                                    notifier.thermalThreshold = AlertState.thermalTriggerCelsius
                                    notifier.bloatThresholdMB = 500
                                    notifier.diskThreshold = 0.90
                                } label: {
                                    Text(l10n.notifyResetThresholds)
                                        .font(PharosFont.caption)
                                        .foregroundStyle(PharosColor.accent)
                                }
                                .buttonStyle(.borderless)
                            }
                        }

                        if notifier.denied && notifier.anyEnabled {
                            PharosBanner(kind: .warning, text: l10n.notificationsDenied) {
                                Button(l10n.openSystemNotificationSettings) {
                                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.notifications") {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .font(PharosFont.caption)
                            }
                        }
                    }
                    .onAppear { notifier.refreshAuthorization() }
                }
            }

            // 6.2 Runaway Process Guard & Auto-Kill (CPU / Memory Watchdog)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                HStack(spacing: PharosSpacing.s) {
                    SettingsSectionHeader(title: l10n.watchdogSettingsTitle, systemImage: "shield.lefthalf.filled")
                    Spacer()
                    if notifier.watchdog != WatchdogRuleConfig() {
                        Button {
                            notifier.watchdog = WatchdogRuleConfig()
                            store.refreshWatchdogSchedule()
                        } label: {
                            Text(l10n.watchdogResetDefaults)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.accent)
                        }
                        .buttonStyle(.borderless)
                    }
                }

                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        PharosSettingRow(
                            title: l10n.watchdogProcessMemAlertTitle,
                            systemImage: "bell.badge",
                            caption: l10n.watchdogProcessMemAlertCaption(scrubbingWatchdogAlertMem ?? notifier.watchdog.alertMemoryGB)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.watchdog.alertMemoryGB },
                                        set: { notifier.watchdog.alertMemoryGB = $0 }
                                    ),
                                    range: 4...96,
                                    step: 4,
                                    majorStep: 16,
                                    unit: " GB",
                                    accentColor: PharosColor.warning,
                                    isDisabled: !notifier.watchdog.alertOnMemory,
                                    wheelWidth: 80,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingWatchdogAlertMem = $0 }
                                )
                                Toggle("", isOn: Binding(
                                    get: { notifier.watchdog.alertOnMemory },
                                    set: { notifier.watchdog.alertOnMemory = $0 }
                                )).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(
                            title: l10n.watchdogProcessCPUAlertTitle,
                            systemImage: "cpu",
                            caption: l10n.watchdogProcessCPUAlertCaption(scrubbingWatchdogAlertCPU ?? notifier.watchdog.alertCPUPercent)
                        ) {
                            HStack(spacing: 10) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.watchdog.alertCPUPercent },
                                        set: { notifier.watchdog.alertCPUPercent = $0 }
                                    ),
                                    range: 100...400,
                                    step: 10,
                                    majorStep: 50,
                                    unit: "%",
                                    accentColor: PharosColor.warning,
                                    isDisabled: !notifier.watchdog.alertOnCPU,
                                    wheelWidth: 78,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingWatchdogAlertCPU = $0 }
                                )
                                Toggle("", isOn: Binding(
                                    get: { notifier.watchdog.alertOnCPU },
                                    set: { notifier.watchdog.alertOnCPU = $0 }
                                )).labelsHidden()
                            }
                        }
                        PharosListDivider()
                        PharosSettingRow(
                            title: l10n.watchdogMasterToggle,
                            systemImage: "bolt.shield.fill",
                            caption: l10n.watchdogMasterCaption
                        ) {
                            Toggle("", isOn: Binding(
                                get: { notifier.watchdog.autoKillEnabled },
                                set: {
                                    notifier.watchdog.autoKillEnabled = $0
                                    store.refreshWatchdogSchedule()
                                }
                            )).labelsHidden()
                        }

                        if notifier.watchdog.autoKillEnabled {
                            PharosListDivider()
                            PharosSettingRow(
                                title: l10n.watchdogScopeTitle,
                                systemImage: "checklist.checked",
                                caption: l10n.watchdogScopeCaption
                            ) {
                                Picker("", selection: Binding(
                                    get: { notifier.watchdog.scope },
                                    set: { notifier.watchdog.scope = $0 }
                                )) {
                                    Text(l10n.watchdogScopeScriptsOnly).tag(WatchdogScope.scriptsOnly)
                                    Text(l10n.watchdogScopeUnprotected).tag(WatchdogScope.unprotectedProcesses)
                                }
                                .pickerStyle(.menu)
                                .labelsHidden()
                                .frame(width: 190)
                            }
                            PharosListDivider()
                            PharosSettingRow(
                                title: l10n.watchdogMemoryKillTitle,
                                systemImage: "memorychip",
                                caption: l10n.watchdogMemoryKillCaption(scrubbingWatchdogKillMem ?? notifier.watchdog.memoryTriggerGB)
                            ) {
                                HStack(spacing: 10) {
                                    VerticalMechanicalWheel(
                                        value: Binding(
                                            get: { notifier.watchdog.memoryTriggerGB },
                                            set: { notifier.watchdog.memoryTriggerGB = $0 }
                                        ),
                                        range: 4...128,
                                        step: 4,
                                        majorStep: 16,
                                        unit: " GB",
                                        accentColor: PharosColor.error,
                                        isDisabled: !notifier.watchdog.autoKillOnMemory,
                                        wheelWidth: 82,
                                        wheelHeight: 38,
                                        onScrubChange: { scrubbingWatchdogKillMem = $0 }
                                    )
                                    Toggle("", isOn: Binding(
                                        get: { notifier.watchdog.autoKillOnMemory },
                                        set: { notifier.watchdog.autoKillOnMemory = $0 }
                                    )).labelsHidden()
                                }
                            }
                            PharosListDivider()
                            PharosSettingRow(
                                title: l10n.watchdogCPUKillTitle,
                                systemImage: "cpu",
                                caption: l10n.watchdogCPUKillCaption(scrubbingWatchdogKillCPU ?? notifier.watchdog.cpuTriggerPercent)
                            ) {
                                HStack(spacing: 10) {
                                    VerticalMechanicalWheel(
                                        value: Binding(
                                            get: { notifier.watchdog.cpuTriggerPercent },
                                            set: { notifier.watchdog.cpuTriggerPercent = $0 }
                                        ),
                                        range: 70...400,
                                        step: 5,
                                        majorStep: 25,
                                        unit: "%",
                                        accentColor: PharosColor.error,
                                        isDisabled: !notifier.watchdog.autoKillOnCPU,
                                        wheelWidth: 78,
                                        wheelHeight: 38,
                                        onScrubChange: { scrubbingWatchdogKillCPU = $0 }
                                    )
                                    Toggle("", isOn: Binding(
                                        get: { notifier.watchdog.autoKillOnCPU },
                                        set: { notifier.watchdog.autoKillOnCPU = $0 }
                                    )).labelsHidden()
                                }
                            }
                            PharosListDivider()
                            PharosSettingRow(
                                title: l10n.watchdogSustainedTitle,
                                systemImage: "clock.arrow.circlepath",
                                caption: l10n.watchdogSustainedCaption(scrubbingWatchdogTicks ?? notifier.watchdog.sustainedTicksRequired)
                            ) {
                                VerticalMechanicalWheel(
                                    value: Binding(
                                        get: { notifier.watchdog.sustainedTicksRequired },
                                        set: { notifier.watchdog.sustainedTicksRequired = $0 }
                                    ),
                                    range: 1...12,
                                    step: 1,
                                    majorStep: 3,
                                    unit: "",
                                    accentColor: PharosColor.accent,
                                    wheelWidth: 68,
                                    wheelHeight: 38,
                                    onScrubChange: { scrubbingWatchdogTicks = $0 }
                                )
                            }
                        }
                    }
                }
            }

            // 6.5 Lid-Closed Guard Ranges (MacBooks with battery & lid only; auto-saved)
            if battery.reading.hasBattery {
                VStack(alignment: .leading, spacing: PharosSpacing.s) {
                HStack(spacing: PharosSpacing.s) {
                    SettingsSectionHeader(title: l10n.clamshellRangeSettingsTitle, systemImage: "laptopcomputer")

                    if fanStore.clamshellRangeLastSavedAt != nil {
                        Label(l10n.autoSavedBadge, systemImage: "checkmark.circle.fill")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(PharosColor.success)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(PharosColor.success.opacity(0.12)))
                            .transition(.opacity)
                    }

                    Spacer()
                    if fanStore.clamshellThermalMin != 78 || fanStore.clamshellThermalMax != 94
                        || fanStore.clamshellBatteryMin != 10 || fanStore.clamshellBatteryMax != 50 {
                        Button {
                            fanStore.resetClamshellRanges()
                        } label: {
                            Text(l10n.clamshellRangeReset)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(PharosColor.accent.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: fanStore.clamshellRangeLastSavedAt)

                PharosCard(padding: 14) {
                    VStack(spacing: 10) {
                        PharosSettingRow(
                            title: l10n.clamshellThermalRangeLabel,
                            systemImage: "thermometer.medium",
                            caption: l10n.clamshellThermalRangeHint
                        ) {
                            RangeBoundWheels(
                                minValue: $fanStore.clamshellThermalMin,
                                maxValue: $fanStore.clamshellThermalMax,
                                hardMin: Int(ClamshellPolicy.minThermalAbortCelsius),
                                hardMax: Int(ClamshellPolicy.maxThermalAbortCelsius),
                                minSpan: 4,
                                majorStep: 5,
                                unit: "°C",
                                accentColor: PharosColor.warning
                            )
                        }

                        PharosListDivider()

                        PharosSettingRow(
                            title: l10n.clamshellBatteryRangeLabel,
                            systemImage: "battery.25",
                            caption: l10n.clamshellBatteryRangeHint
                        ) {
                            RangeBoundWheels(
                                minValue: $fanStore.clamshellBatteryMin,
                                maxValue: $fanStore.clamshellBatteryMax,
                                hardMin: ClamshellPolicy.minBatteryFloorPercent,
                                hardMax: ClamshellPolicy.maxBatteryFloorPercent,
                                minSpan: 5,
                                majorStep: 5,
                                unit: "%",
                                accentColor: PharosColor.success
                            )
                        }
                    }
                }
            }
            }

            // 7. Chromium Browsers (Globe Americas icon)
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SettingsSectionHeader(title: l10n.browsersSettings, systemImage: "globe.americas.fill")
                PharosCard(padding: 14) {
                    BrowserSettingsForm()
                }
            }

            // 8. Privacy & Data Notice Banner
            PharosBanner(kind: .info, text: l10n.dataNotice)

            // 9. Footer (Matching reference app footer)
            HStack {
                Text("Pharos v\(updateStore.currentVersion) · macOS 14+")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textTertiary)
                Spacer()
                Link("github.com/Zhengyuuuui/Pharos", destination: URL(string: "https://github.com/Zhengyuuuui/Pharos")!)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.accent)
                Spacer()
                Text(l10n.footerCrafted)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textTertiary)
            }
            .padding(.top, PharosSpacing.s)
            .padding(.bottom, PharosSpacing.l)
        }
        .alert(l10n.resetAllSettings, isPresented: $showResetAlert) {
            Button(l10n.cancel, role: .cancel) {}
            Button(l10n.resetAllSettings, role: .destructive) {
                store.resetSettings()
                l10n.resetLanguage()
                PopoverLayoutStore.shared.reset()
                menuBar.reset()
                workspaces.resetSettings()
                notifier.resetSettings()
                chrome.resetSettings()
                packageStore.resetSettings()
                agentStore.resetSettings()
                CleanupStoreHolder.shared.resetSettings()
                BatteryStore.shared.setSystemMode()
                BatteryStore.shared.resetSettings()
                FanStore.shared.setSystemMode()
                FanStore.shared.resetSettings()
                gauge3DAcceleration = true
                popoverGaussianBlur = true
                trafficLightGlassTransparency = 0.75
                UserDefaults.standard.removeObject(forKey: "pharos.showInspector")
                UserDefaults.standard.removeObject(forKey: "pharos.fanViewMode")
                UserDefaults.standard.removeObject(forKey: "popoverTab")
                // OnboardingPolicy.completedVersionKey is deliberately kept: resetting preferences must not re-trigger onboarding.
                if launchAtLogin {
                    LoginItemCompat.disableQuietly()
                    launchAtLogin = LoginItemCompat.isEnabled
                }
                loginError = nil
                backupMessage = l10n.resetSettingsDone
            }
        } message: {
            Text(l10n.resetAllSettingsConfirm)
        }
    }

    // MARK: - About & Software Update Helpers

    private var cliStatusCaption: String {
        switch cliInstaller.status {
        case .installed(let linkPath, _):
            return l10n.cliStatusInstalled(linkPath)
        case .pointingElsewhere(let linkPath, let target):
            return l10n.cliStatusPointingElsewhere(linkPath, target)
        case .conflictFile(let path):
            return l10n.cliStatusConflict(path)
        case .notInstalled(let preferredPath, let requiresAdmin):
            return l10n.cliStatusNotInstalled(preferredPath, requiresAdmin: requiresAdmin)
        }
    }

    private var updateStatusSubtitle: String {
        switch updateStore.state {
        case .idle:
            if let last = updateStore.lastCheckedDate {
                let formatter = DateFormatter()
                formatter.dateStyle = .none
                formatter.timeStyle = .short
                return "\(l10n.openSourceSubtitle) · \(l10n.updated(formatter.string(from: last)))"
            }
            return l10n.openSourceSubtitle
        case .checking:
            return l10n.checkingForUpdates
        case .upToDate:
            return l10n.upToDate
        case let .available(m):
            return "\(l10n.updateAvailable): v\(m.version)"
        case .downloading:
            return l10n.updateDownloading
        case .verifying:
            return l10n.updateVerifying
        case .installing:
            return l10n.updateInstalling
        case .failed:
            return l10n.updateFailed
        }
    }

    private var progressStatusText: String {
        switch updateStore.state {
        case .downloading:
            return l10n.updateDownloading
        case .verifying:
            return l10n.updateVerifying
        case .installing:
            return l10n.updateInstalling
        default:
            return ""
        }
    }

    private var aboutAndSoftwareUpdatesSection: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.s) {
            SettingsSectionHeader(title: l10n.aboutAndSoftwareUpdates, systemImage: "arrow.triangle.2.circlepath.circle.fill")
            PharosCard(padding: 16) {
                VStack(spacing: 14) {
                    // Header row: Icon, App title & Version, Subtitle, Action Buttons
                    HStack(alignment: .center, spacing: 14) {
                        Image(nsImage: NSApp.applicationIconImage ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))
                            .resizable()
                            .frame(width: 44, height: 44)

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 8) {
                                Text("Pharos v\(updateStore.currentVersion)")
                                    .font(PharosFont.sectionTitle)
                                    .foregroundStyle(PharosColor.textPrimary)

                                if let manifest = updateStore.availableManifest {
                                    HStack(spacing: 4) {
                                        Image(systemName: "sparkles")
                                            .font(.system(size: 9, weight: .bold))
                                        Text("v\(manifest.version) \(l10n.readyBadge)")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .foregroundStyle(PharosColor.amber)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(PharosColor.amber.opacity(0.15)))
                                } else if case .upToDate = updateStore.state {
                                    HStack(spacing: 4) {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: 9, weight: .bold))
                                        Text(l10n.upToDateBadge)
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                    .foregroundStyle(PharosColor.success)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2.5)
                                    .background(Capsule().fill(PharosColor.success.opacity(0.15)))
                                }
                            }

                            Text(updateStatusSubtitle)
                                .font(PharosFont.caption)
                                .foregroundStyle(updateStore.availableManifest != nil ? PharosColor.amber : PharosColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        HStack(spacing: 8) {
                            // Check for Updates button
                            Button {
                                updateStore.checkForUpdates(manual: true)
                            } label: {
                                HStack(spacing: 5) {
                                    if updateStore.isChecking {
                                        ProgressView()
                                            .controlSize(.small)
                                            .scaleEffect(0.7)
                                    } else {
                                        Image(systemName: "arrow.clockwise")
                                            .font(.system(size: 11, weight: .semibold))
                                    }
                                    Text(updateStore.isChecking ? l10n.checkingForUpdates : l10n.checkForUpdates)
                                }
                                .font(PharosFont.rowLabel)
                                .foregroundStyle(PharosColor.textPrimary)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(Capsule().fill(PharosColor.fill))
                                .overlay(Capsule().stroke(Color.secondary.opacity(0.3), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                            .disabled(updateStore.isWorking || updateStore.isChecking)

                            // GitHub button
                            Button {
                                NSWorkspace.shared.open(URL(string: "https://github.com/Zhengyuuuui/Pharos")!)
                            } label: {
                                HStack(spacing: 4) {
                                    Text(l10n.viewOnGitHub)
                                    Image(systemName: "arrow.up.forward.app")
                                        .font(.system(size: 10))
                                }
                                .font(PharosFont.rowLabel)
                                .foregroundStyle(PharosColor.textPrimary)
                                .padding(.horizontal, 12)
                                .frame(height: 30)
                                .background(Capsule().fill(PharosColor.fill))
                                .overlay(Capsule().stroke(Color.secondary.opacity(0.3), lineWidth: 0.5))
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    // Available Update details panel
                    if case let .available(manifest) = updateStore.state {
                        VStack(alignment: .leading, spacing: 10) {
                            Divider()

                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        Text("v\(manifest.version)")
                                            .font(.system(size: 13, weight: .bold))
                                            .foregroundStyle(PharosColor.textPrimary)
                                        if let size = manifest.dmgSize, size > 0 {
                                            Text("· \(ByteFormat.disk(UInt64(size)))")
                                                .font(PharosFont.caption)
                                                .foregroundStyle(PharosColor.textSecondary)
                                        }
                                        if let published = manifest.publishedAt {
                                            Text("· \(published.prefix(10))")
                                                .font(PharosFont.captionDigits)
                                                .foregroundStyle(PharosColor.textTertiary)
                                        }
                                    }

                                    if !manifest.notes.isEmpty {
                                        Text(manifest.notes.trimmingCharacters(in: .whitespacesAndNewlines).prefix(240) + (manifest.notes.count > 240 ? "…" : ""))
                                            .font(PharosFont.caption)
                                            .foregroundStyle(PharosColor.textSecondary)
                                            .lineLimit(3)
                                    }

                                    Button {
                                        showReleaseNotesSheet = true
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "doc.text.magnifyingglass")
                                                .font(.system(size: 10))
                                            Text(l10n.viewReleaseNotes)
                                        }
                                        .font(PharosFont.caption)
                                        .foregroundStyle(PharosColor.accent)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.top, 2)
                                }

                                Spacer(minLength: 12)

                                HStack(spacing: 8) {
                                    Button {
                                        NSWorkspace.shared.open(manifest.dmgUrl)
                                    } label: {
                                        Text(l10n.manualDownloadDMG)
                                            .font(PharosFont.rowLabel)
                                            .foregroundStyle(PharosColor.textSecondary)
                                            .padding(.horizontal, 10)
                                            .frame(height: 28)
                                            .background(Capsule().fill(PharosColor.fill))
                                            .overlay(Capsule().stroke(Color.secondary.opacity(0.3), lineWidth: 0.5))
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        updateStore.downloadAndInstall(manifest)
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "arrow.down.circle.fill")
                                                .font(.system(size: 11, weight: .bold))
                                            Text(l10n.updateAndRestart)
                                        }
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(PharosColor.onAccent)
                                        .padding(.horizontal, 14)
                                        .frame(height: 28)
                                        .background(Capsule().fill(PharosColor.accentFill))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    // Progress View (Downloading / Verifying / Installing)
                    if updateStore.isWorking {
                        VStack(alignment: .leading, spacing: 8) {
                            Divider()

                            HStack {
                                Text(progressStatusText)
                                    .font(PharosFont.caption)
                                    .foregroundStyle(PharosColor.textPrimary)

                                Spacer()

                                if case let .downloading(_, progress, downloaded, total) = updateStore.state {
                                    Text("\(ByteFormat.disk(UInt64(max(0, downloaded)))) / \(total > 0 ? ByteFormat.disk(UInt64(total)) : "--") (\(Int(progress * 100))%)")
                                        .font(PharosFont.captionDigits)
                                        .foregroundStyle(PharosColor.textSecondary)
                                }
                            }

                            if case let .downloading(_, progress, _, _) = updateStore.state {
                                ProgressView(value: progress)
                                    .progressViewStyle(.linear)
                            } else {
                                ProgressView()
                                    .progressViewStyle(.linear)
                            }
                        }
                    }

                    // Error Banner
                    if case let .failed(msg) = updateStore.state {
                        VStack(spacing: 8) {
                            Divider()
                            HStack {
                                PharosBanner(kind: .warning, text: msg)
                                Spacer(minLength: 8)
                                Button(l10n.updateRetry) {
                                    updateStore.checkForUpdates(manual: true)
                                }
                                .font(PharosFont.rowLabel)
                                .buttonStyle(.pharos)
                            }
                        }
                    }

                    Divider()

                    // Automatically check for updates toggle
                    PharosSettingRow(
                        title: l10n.autoCheckUpdates,
                        systemImage: "clock.arrow.2.circlepath",
                        help: l10n.autoCheckUpdatesDesc
                    ) {
                        Toggle("", isOn: $updateStore.autoCheckEnabled)
                            .toggleStyle(.switch)
                    }
                }
            }
            .sheet(isPresented: $showReleaseNotesSheet) {
                if let manifest = updateStore.availableManifest {
                    ReleaseNotesSheetView(manifest: manifest) {
                        showReleaseNotesSheet = false
                        updateStore.downloadAndInstall(manifest)
                    }
                }
            }
        }
    }
}

// MARK: - Reusable Setting UI Helpers

private struct SettingsSectionHeader: View {
    let title: String
    let systemImage: String

    var body: some View {
        HStack(spacing: PharosSpacing.s) {
            Image(systemName: systemImage)
                .font(PharosFont.sectionTitle)
                .foregroundStyle(PharosColor.textPrimary)
            Text(title)
                .font(PharosFont.sectionTitle)
                .foregroundStyle(PharosColor.textPrimary)
        }
        .padding(.horizontal, PharosSpacing.xs)
    }
}

private struct CapsuleActionButton: View {
    let title: String
    var systemImage: String? = nil
    var isDestructive: Bool = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(PharosFont.caption)
                }
                Text(title)
                    .font(PharosFont.rowLabel)
                    .lineLimit(1)
            }
            .foregroundStyle(isDestructive ? PharosColor.error : PharosColor.textPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: 34)
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? PharosColor.fillPressed : PharosColor.fill)
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(isDestructive ? PharosColor.error.opacity(0.3) : PharosColor.separator.opacity(0.3), lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

// MARK: - Traffic Lights Frosted Glass Setting & Live Preview

private struct TrafficLightsGlassSettingSection: View {
    @Binding var transparency: Double
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            // Left: Miniature live snapshot of the top-left sidebar & 3 traffic light buttons
            TrafficLightsGlassPreview(transparency: transparency)

            // Right: Title, percentage badge, slider, and description
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .font(PharosFont.body)
                        .foregroundStyle(PharosColor.textSecondary)
                    Text(l10n.trafficLightGlassTitle)
                        .font(PharosFont.rowLabel)
                        .foregroundStyle(PharosColor.textPrimary)
                    Spacer()
                    Text("\(Int((transparency * 100).rounded()))%")
                        .font(PharosFont.captionDigits)
                        .fontWeight(.semibold)
                        .foregroundStyle(PharosColor.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(PharosColor.accent.opacity(0.12)))
                }

                HStack(spacing: 8) {
                    Text(l10n.trafficLightGlassFrosted)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                    Slider(value: $transparency, in: 0.0...1.0)
                        .tint(PharosColor.accent)
                    Text(l10n.trafficLightGlassClear)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                }

                Text(l10n.trafficLightGlassHint)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct TrafficLightsGlassPreview: View {
    let transparency: Double
    @ObservedObject private var l10n = L10n.shared

    private var simulatedList: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Row 1: Overlapping right behind the 3 traffic lights (scrolled up state)
            HStack(spacing: 8) {
                Image(systemName: "square.grid.2x2")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PharosColor.accent)
                    .frame(width: 16)
                Text(l10n.dashboard)
                    .font(PharosFont.rowLabel)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("12")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(PharosColor.fill))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(PharosColor.accent.opacity(0.12))
            )

            // Row 2: Partially entering the bottom of the blur zone
            HStack(spacing: 8) {
                Image(systemName: "memorychip")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                    .frame(width: 16)
                Text(l10n.systemMemory)
                    .font(PharosFont.rowLabel)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("68%")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)

            // Row 3: Sharp below the blur zone
            HStack(spacing: 8) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                    .frame(width: 16)
                Text(l10n.diskUsage)
                    .font(PharosFont.rowLabel)
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text("42%")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
        }
        .padding(.horizontal, 8)
        .padding(.top, 6)
    }

    var body: some View {
        let t = min(1.0, max(0.0, transparency))
        let blurRadius = 0.8 + (1.0 - t) * 7.2
        let veilOpacity = (1.0 - t) * 0.82

        ZStack(alignment: .topLeading) {
            // 1. Base sharp list (masked out in the top traffic-lights row)
            simulatedList
                .frame(width: 196, height: 86, alignment: .topLeading)
                .mask(
                    VStack(spacing: 0) {
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0.0),
                                .init(color: .clear, location: 0.65),
                                .init(color: .black.opacity(0.5), location: 0.85),
                                .init(color: .black, location: 1.0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: 38)
                        Rectangle().fill(.black)
                    }
                )

            // 2. Frosted glass top row (exact same formula as MainWindowView)
            ZStack(alignment: .top) {
                simulatedList
                    .frame(width: 196, height: 46, alignment: .topLeading)
                    .background(PharosColor.surface)
                    .clipped()
                    .blur(radius: blurRadius)

                PharosColor.surface.opacity(veilOpacity)
            }
            .frame(width: 196, height: 38, alignment: .top)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.65),
                        .init(color: .black.opacity(0.45), location: 0.85),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .shadow(color: Color.black.opacity(0.08), radius: 4, x: 0, y: 2)

            // 3. Simulated macOS top-left 3 traffic light buttons on top
            HStack(spacing: 8) {
                Circle()
                    .fill(Color(red: 1.0, green: 0.373, blue: 0.341))
                    .overlay(Circle().stroke(Color(red: 0.878, green: 0.267, blue: 0.243), lineWidth: 0.5))
                    .frame(width: 12, height: 12)
                Circle()
                    .fill(Color(red: 0.996, green: 0.737, blue: 0.180))
                    .overlay(Circle().stroke(Color(red: 0.847, green: 0.620, blue: 0.141), lineWidth: 0.5))
                    .frame(width: 12, height: 12)
                Circle()
                    .fill(Color(red: 0.157, green: 0.784, blue: 0.251))
                    .overlay(Circle().stroke(Color(red: 0.102, green: 0.671, blue: 0.161), lineWidth: 0.5))
                    .frame(width: 12, height: 12)
            }
            .padding(.leading, 12)
            .padding(.top, 11)
        }
        .frame(width: 196, height: 86)
        .background(PharosColor.surface)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(PharosColor.separator.opacity(0.45), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.08), radius: 6, x: 0, y: 2)
        .allowsHitTesting(false)
    }
}

// MARK: - Release Notes Modal Sheet (v3.2.0 Demo & Production)

struct ReleaseNotesSheetView: View {
    let manifest: ReleaseManifest
    let onUpdate: () -> Void
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(alignment: .top, spacing: 14) {
                Image(nsImage: NSApp.applicationIconImage ?? NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath))
                    .resizable()
                    .frame(width: 44, height: 44)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Pharos v\(manifest.version)")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(PharosColor.textPrimary)

                        HStack(spacing: 4) {
                            Image(systemName: "sparkles")
                                .font(.system(size: 9, weight: .bold))
                            Text(l10n.readyBadge)
                                .font(.system(size: 9.5, weight: .bold))
                        }
                        .foregroundStyle(PharosColor.amber)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(PharosColor.amber.opacity(0.15)))
                    }

                    Text(l10n.isChinese ? "一次安装，自此常新 · 纤毫毕现，视界无遮" : "Install Once, Forever Fresh · Unobstructed Focus")
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }

                Spacer()

                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(PharosColor.textTertiary)
                }
                .buttonStyle(.plain)
            }
            .padding(16)
            .background(PharosColor.surfaceSecondary)

            Divider()

            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    // Feature Highlight Cards
                    featureHighlightRow(
                        icon: "bolt.horizontal.circle.fill",
                        iconColor: PharosColor.accent,
                        title: l10n.isChinese ? "Spotlight 节点调度与实例直通" : "Spotlight Route Dispatcher",
                        desc: l10n.isChinese ? "380×430 悬浮岛设计，支持实例级网络直通，毫秒级模糊检索与地区分片过滤。" : "Spotlight floating popover with instance route dispatching and instant fuzzy search."
                    )

                    featureHighlightRow(
                        icon: "antenna.radiowaves.left.and.right",
                        iconColor: PharosColor.success,
                        title: l10n.isChinese ? "内核级全并发毫秒探活" : "Concurrent Millisecond Latency Telemetry",
                        desc: l10n.isChinese ? "真机双向往返时延极速遥测，最优高速链路自动置顶，告别卡顿与级联层级。" : "Kernel-level bidirectional telemetry with automatic top-ranking of fastest links."
                    )

                    featureHighlightRow(
                        icon: "slider.horizontal.below.rectangle",
                        iconColor: Color.blue,
                        title: l10n.isChinese ? "PharosSlimScroller 3.5pt 极窄浮动滚动条" : "PharosSlimScroller 3.5pt Ultra-Slim Scrollbar",
                        desc: l10n.isChinese ? "阻尼悬浮、完全透明槽位、动态微光，视界无遮，消除外接鼠标粗黑底槽。" : "3.5pt floating pill, zero-gutter transparency, and dynamic sheen without OS intrusion."
                    )

                    featureHighlightRow(
                        icon: "arrow.triangle.2.circlepath.circle.fill",
                        iconColor: PharosColor.amber,
                        title: l10n.isChinese ? "应用内边缘静默自更新" : "In-App Edge Atomic Self-Update",
                        desc: l10n.isChinese ? "Cloudflare Worker 边缘网关毫秒分发，SHA-256 + CodeSign 双重验签与原子热更。" : "Cloudflare Worker edge gateway distribution with dual verification and atomic relaunch."
                    )

                    if !manifest.notes.isEmpty {
                        Divider()
                            .padding(.vertical, 2)

                        Text(l10n.releaseNotes)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(PharosColor.textPrimary)

                        Text(manifest.notes.trimmingCharacters(in: .whitespacesAndNewlines))
                            .font(.system(size: 11))
                            .foregroundStyle(PharosColor.textSecondary)
                            .lineSpacing(3)
                            .textSelection(.enabled)
                    }
                }
                .padding(16)
            }
            .pharosSlimScroller()

            Divider()

            // Footer
            HStack {
                if let size = manifest.dmgSize, size > 0 {
                    Text("\(ByteFormat.disk(UInt64(size))) · SHA-256 Verified")
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(PharosColor.textTertiary)
                }

                Spacer()

                Button(l10n.isChinese ? "稍后" : "Later") {
                    dismiss()
                }
                .buttonStyle(.pharos)
                .controlSize(.small)

                Button {
                    dismiss()
                    onUpdate()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(l10n.updateAndRestart)
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PharosColor.onAccent)
                    .padding(.horizontal, 14)
                    .frame(height: 28)
                    .background(Capsule().fill(PharosColor.accentFill))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(PharosColor.surfaceSecondary)
        }
        .frame(width: 480, height: 490)
    }

    private func featureHighlightRow(icon: String, iconColor: Color, title: String, desc: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(iconColor)
                .frame(width: 20)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(PharosColor.textPrimary)
                Text(desc)
                    .font(.system(size: 10.5))
                    .foregroundStyle(PharosColor.textSecondary)
                    .lineSpacing(2)
            }
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(PharosColor.fill)
        )
    }
}

/// Paired min–max vertical clock-drum wheels for customizing guard threshold ranges safely.
private struct RangeBoundWheels: View {
    @Binding var minValue: Int
    @Binding var maxValue: Int
    let hardMin: Int
    let hardMax: Int
    let minSpan: Int
    let majorStep: Int
    let unit: String
    let accentColor: Color

    var body: some View {
        HStack(spacing: 6) {
            VerticalMechanicalWheel(
                value: $minValue,
                range: hardMin...max(hardMin, maxValue - minSpan),
                majorStep: majorStep,
                unit: unit,
                accentColor: accentColor,
                wheelWidth: 72,
                wheelHeight: 38
            )

            Text("–")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(PharosColor.textTertiary)

            VerticalMechanicalWheel(
                value: $maxValue,
                range: min(hardMax, minValue + minSpan)...hardMax,
                majorStep: majorStep,
                unit: unit,
                accentColor: accentColor,
                wheelWidth: 72,
                wheelHeight: 38
            )
        }
    }
}
