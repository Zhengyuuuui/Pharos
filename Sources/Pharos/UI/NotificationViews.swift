import SwiftUI
import PharosCore

// MARK: - Unified Floating Pill Model

struct FloatingPillItem: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    let actionLabel: String?
    let autoDismissSeconds: Double?
    let onAction: (() -> Void)?
    let onDismiss: () -> Void
}

// MARK: - Morphing Line-to-Pill Toast

/// Starts as a compact glowing horizontal stem, morphs smoothly into a frosted glass pill,
/// and anchors a razor-thin 1.5pt linear gradient strip along its bottom edge.
private struct MorphingLineToastCard: View {
    let item: FloatingPillItem
    let extraCount: Int
    let onExpandStack: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isExpanded = false
    @State private var barProgress: CGFloat = 0

    private let cornerRadius: CGFloat = 15

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            if !isExpanded && !reduceMotion {
                // Phase 1: Pure horizontal luminous line stem before morphing open
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [item.tint.opacity(0.4), item.tint, item.tint.opacity(0.4)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: 68, height: 5)
                    .shadow(color: item.tint.opacity(0.45), radius: 6, y: 1)
                    .transition(.opacity)
            } else {
                // Phase 2: Expanded calm frosted pill
                VStack(spacing: 0) {
                    HStack(spacing: 9) {
                        Button {
                            if let onAction = item.onAction {
                                onAction()
                            } else {
                                item.onDismiss()
                            }
                        } label: {
                            HStack(spacing: 9) {
                                ZStack {
                                    Circle()
                                        .fill(item.tint.opacity(0.14))
                                        .frame(width: 24, height: 24)
                                    Image(systemName: item.icon)
                                        .font(.system(size: 11.5, weight: .semibold))
                                        .foregroundStyle(item.tint)
                                }

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(PharosColor.textPrimary)
                                        .lineLimit(1)
                                    Text(item.subtitle)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(PharosColor.textSecondary)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 8)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if extraCount > 0, let onExpandStack {
                            Button(action: onExpandStack) {
                                Text(L10n.shared.notificationMoreCount(extraCount))
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(PharosColor.textSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(PharosColor.fill))
                            }
                            .buttonStyle(.plain)
                        }

                        if let actionLabel = item.actionLabel, let onAction = item.onAction {
                            Button(action: onAction) {
                                Text(actionLabel)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(item.tint)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 3.5)
                                    .background(Capsule().fill(item.tint.opacity(0.12)))
                            }
                            .buttonStyle(.plain)
                        }

                        Button(action: item.onDismiss) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(PharosColor.textTertiary)
                                .frame(width: 19, height: 19)
                                .background(Circle().fill(PharosColor.fill.opacity(0.65)))
                        }
                        .buttonStyle(.plain)
                        .help(L10n.shared.dismissBanner)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)

                    // 1.5pt bottom linear progress / reveal line
                    GeometryReader { geo in
                        let w = max(0, geo.size.width * barProgress)
                        ZStack(alignment: .leading) {
                            Rectangle().fill(item.tint.opacity(0.10))
                            Rectangle()
                                .fill(
                                    LinearGradient(
                                        colors: [item.tint.opacity(0.55), item.tint],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .frame(width: w)
                        }
                    }
                    .frame(height: 1.5)
                }
                .background(shape.fill(.regularMaterial))
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.24), PharosColor.separator.opacity(0.45)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 0.65
                    )
                )
                .clipShape(shape)
                .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.92, anchor: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            if reduceMotion {
                isExpanded = true
                barProgress = 1.0
                return
            }
            isExpanded = false
            barProgress = item.autoDismissSeconds != nil ? 1.0 : 0.0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.09) {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.80)) {
                    isExpanded = true
                }
                if let duration = item.autoDismissSeconds {
                    withAnimation(.linear(duration: duration)) {
                        barProgress = 0.0
                    }
                } else {
                    withAnimation(.easeOut(duration: 0.65)) {
                        barProgress = 1.0
                    }
                }
            }
        }
    }
}

// MARK: - Bottom-Center Floating Notification Overlay

/// Non-intrusive bottom-centered floating morphing pill stack over `detailView` (never blocks page headers).
struct FloatingNotificationPillOverlay: View {
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var updateStore = UpdateStore.shared
    @ObservedObject private var cliInstaller = CLIInstaller.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: MainWindowView.SidebarItem?
    @Binding var dismissedUpdateVersion: String?

    @State private var stackExpanded = false

    private var items: [FloatingPillItem] {
        var list: [FloatingPillItem] = []

        if let demo = notifier.demoToastBanner {
            list.append(FloatingPillItem(
                id: demo.id,
                icon: demo.icon,
                title: demo.title,
                subtitle: demo.subtitle,
                tint: PharosColor.accent,
                actionLabel: nil,
                autoDismissSeconds: 4.1,
                onAction: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        notifier.dismissDemoToast(markRead: true)
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        notifier.dismissDemoToast(markRead: true)
                    }
                }
            ))
        }

        for alert in notifier.activeInAppAlerts {
            list.append(FloatingPillItem(
                id: alert.id,
                icon: alert.icon,
                title: alert.title,
                subtitle: alert.subtitle,
                tint: tint(for: alert.level),
                actionLabel: l10n.viewDetailsAction,
                autoDismissSeconds: nil,
                onAction: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selection = alert.targetItem
                        notifier.dismissInAppAlert(id: alert.id)
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        notifier.dismissInAppAlert(id: alert.id)
                    }
                }
            ))
        }

        if let linkPath = cliInstaller.autoInstallSuccessPath {
            list.append(FloatingPillItem(
                id: "cli:auto-installed:\(linkPath)",
                icon: "terminal",
                title: l10n.cliAutoInstalledTitle,
                subtitle: linkPath,
                tint: PharosColor.success,
                actionLabel: nil,
                autoDismissSeconds: 4.5,
                onAction: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        cliInstaller.dismissAutoInstallNotice()
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        cliInstaller.dismissAutoInstallNotice()
                    }
                }
            ))
        } else if let offer = cliInstaller.pendingAdminOffer {
            list.append(FloatingPillItem(
                id: "cli:admin-offer:\(offer.linkPath)",
                icon: "terminal",
                title: l10n.cliOfferTitle,
                subtitle: offer.linkPath,
                tint: PharosColor.accent,
                actionLabel: l10n.cliInstallButton,
                autoDismissSeconds: nil,
                onAction: {
                    cliInstaller.install()
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        cliInstaller.dismissAdminOffer()
                    }
                }
            ))
        }

        if let manifest = updateStore.availableManifest, manifest.version != dismissedUpdateVersion {
            list.append(FloatingPillItem(
                id: "update:\(manifest.version)",
                icon: "sparkles",
                title: l10n.updateAvailable,
                subtitle: "v\(manifest.version)",
                tint: PharosColor.amber,
                actionLabel: l10n.updateNowAction,
                autoDismissSeconds: nil,
                onAction: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selection = .settings
                        dismissedUpdateVersion = manifest.version
                        notifier.markMatchingHistoryRead(prefix: "update:\(manifest.version)")
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        dismissedUpdateVersion = manifest.version
                        notifier.markMatchingHistoryRead(prefix: "update:\(manifest.version)")
                    }
                }
            ))
        }
        return list
    }

    var body: some View {
        let current = items
        if !current.isEmpty {
            VStack(spacing: 6) {
                if current.count == 1 || stackExpanded {
                    if current.count > 1 {
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                stackExpanded = false
                            }
                        } label: {
                            Label(l10n.notificationCollapseStack, systemImage: "chevron.down")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PharosColor.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(.regularMaterial))
                                .overlay(Capsule().strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity)
                    }

                    ForEach(current) { item in
                        MorphingLineToastCard(item: item, extraCount: 0, onExpandStack: nil)
                            .transition(toastTransition)
                    }
                } else {
                    ZStack(alignment: .bottom) {
                        // Ghosted rear pill peeking above in bottom stack
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(.regularMaterial)
                            .frame(height: 38)
                            .overlay(
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5)
                            )
                            .scaleEffect(0.94)
                            .offset(y: -7)
                            .opacity(0.65)

                        MorphingLineToastCard(
                            item: current[0],
                            extraCount: current.count - 1,
                            onExpandStack: {
                                withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
                                    stackExpanded = true
                                }
                            }
                        )
                    }
                    .transition(toastTransition)
                }
            }
            .frame(maxWidth: 480)
            .padding(.bottom, 18)
            .padding(.horizontal, 24)
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.82), value: current.map(\.id))
            .onValueChange(of: current.count) { count in
                if count <= 1 { stackExpanded = false }
            }
        }
    }

    private var toastTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            )
    }

    private func tint(for level: ActiveAlertLevel) -> Color {
        switch level {
        case .info: return PharosColor.accent
        case .warning: return PharosColor.warning
        case .critical: return PharosColor.error
        }
    }
}

// MARK: - Menu Bar Popover Compact Alert Stack

/// Compact morphing alert stack for the 340pt menu bar popover.
struct PopoverAlertStack: View {
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var isExpanded = false

    var body: some View {
        let alerts = notifier.activeInAppAlerts
        if !alerts.isEmpty {
            VStack(spacing: 4) {
                if alerts.count == 1 || isExpanded {
                    ForEach(alerts) { alert in
                        compactAlertCard(alert: alert, extraCount: 0)
                    }
                    if alerts.count > 1 {
                        HStack {
                            Spacer()
                            Button(l10n.notificationCollapseStack) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                    isExpanded = false
                                }
                            }
                            .buttonStyle(.borderless)
                            .font(.system(size: 10))
                        }
                    }
                } else {
                    ZStack(alignment: .top) {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(PharosColor.fill.opacity(0.45))
                            .frame(height: 30)
                            .scaleEffect(0.95)
                            .offset(y: 4)
                        compactAlertCard(alert: alerts[0], extraCount: alerts.count - 1)
                    }
                }
            }
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: alerts.count)
            .onValueChange(of: alerts.count) { count in
                if count <= 1 { isExpanded = false }
            }
        }
    }

    private func compactAlertCard(alert: ActiveAlertBanner, extraCount: Int) -> some View {
        let tint: Color = alert.level == .critical ? PharosColor.error : (alert.level == .warning ? PharosColor.warning : PharosColor.accent)
        return VStack(spacing: 0) {
            HStack(spacing: 6) {
                Button {
                    notifier.dismissInAppAlert(id: alert.id)
                    AppDelegate.shared?.showMainWindow(selecting: alert.targetItem)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: alert.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(tint)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(alert.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(PharosColor.textPrimary)
                                .lineLimit(1)
                            Text(alert.subtitle)
                                .font(.system(size: 9.5))
                                .foregroundStyle(PharosColor.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if extraCount > 0 {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            isExpanded = true
                        }
                    } label: {
                        Text("+\(extraCount)")
                            .font(.system(size: 9.5, weight: .bold).monospacedDigit())
                            .foregroundStyle(PharosColor.textSecondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(PharosColor.fill))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        notifier.dismissInAppAlert(id: alert.id)
                    }
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8, weight: .bold))
                        .foregroundStyle(PharosColor.textTertiary)
                        .frame(width: 16, height: 16)
                        .background(Circle().fill(PharosColor.fill))
                }
                .buttonStyle(.plain)
                .help(l10n.dismissAlert)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)

            Rectangle()
                .fill(LinearGradient(colors: [tint.opacity(0.45), tint], startPoint: .leading, endPoint: .trailing))
                .frame(height: 1.5)
        }
        .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.regularMaterial))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

// MARK: - Sidebar Header Bell Pill & Bento Floating Drawer

/// Sits inline in the top-right of the Left Sidebar header, level with macOS traffic lights.
struct SidebarNotificationBellPill: View {
    @Binding var isPresented: Bool
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared

    private var badgeCount: Int {
        notifier.unreadBadgeCount
    }

    private var hasCritical: Bool {
        notifier.activeInAppAlerts.contains(where: { $0.level == .critical })
    }

    private var pillTint: Color {
        hasCritical ? PharosColor.error : PharosColor.accent
    }

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                isPresented.toggle()
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: badgeCount > 0 ? "bell.badge.fill" : "bell")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(
                        isPresented ? pillTint : (badgeCount > 0 ? pillTint : PharosColor.textSecondary)
                    )

                if badgeCount > 0 {
                    Text("\(min(badgeCount, 99))")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(pillTint)
                }
            }
            .padding(.horizontal, badgeCount > 0 ? 7 : 6)
            .frame(height: 22)
            .background(
                Capsule(style: .continuous)
                    .fill(
                        isPresented
                            ? pillTint.opacity(0.16)
                            : (badgeCount > 0 ? pillTint.opacity(0.10) : PharosColor.fill.opacity(0.75))
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        isPresented ? pillTint.opacity(0.45) : PharosColor.separator.opacity(0.35),
                        lineWidth: 0.5
                    )
            )
        }
        .buttonStyle(.plain)
        .help(l10n.notificationCenterTitle)
    }
}

/// Compact bell trigger inside the Menu Bar Popover header (opens inline notification center view).
struct PopoverHeaderBellButton: View {
    @Binding var isPresented: Bool
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared

    private var badgeCount: Int {
        notifier.unreadBadgeCount
    }

    private var hasCritical: Bool {
        notifier.activeInAppAlerts.contains(where: { $0.level == .critical })
    }

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.2)) {
                isPresented = true
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: badgeCount > 0 ? "bell.badge" : "bell")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(badgeCount > 0 ? (hasCritical ? PharosColor.error : PharosColor.accent) : .secondary)
                    .frame(width: 22, height: 22)

                if badgeCount > 0 {
                    Circle()
                        .fill(hasCritical ? PharosColor.error : PharosColor.accent)
                        .frame(width: 5.5, height: 5.5)
                        .offset(x: -1, y: 2)
                }
            }
        }
        .buttonStyle(.plain)
        .help(l10n.notificationCenterTitle)
    }
}

/// Bento Floating Island Notification Center drawer (replaces clunky arrowed system popovers).
struct BentoNotificationCenterDrawer: View {
    let onSelectTarget: (MainWindowView.SidebarItem) -> Void
    let onOpenSettings: () -> Void
    let onClose: () -> Void

    var body: some View {
        NotificationCenterBody(
            showsBackButton: false,
            onBack: onClose,
            onSelectTarget: onSelectTarget,
            onOpenSettings: onOpenSettings
        )
        .frame(width: 340)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(.regularMaterial)
        )
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(PharosColor.surface.opacity(0.82))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(PharosColor.separator.opacity(0.45), lineWidth: 0.5)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.18), radius: 22, y: 10)
    }
}

/// Inline Notification Center view inside the 340pt Menu Bar Popover (matches SettingsView transition).
struct PopoverNotificationCenterView: View {
    @Binding var isPresented: Bool

    var body: some View {
        NotificationCenterBody(
            showsBackButton: true,
            onBack: {
                withAnimation(.easeOut(duration: 0.2)) {
                    isPresented = false
                }
            },
            onSelectTarget: { item in
                isPresented = false
                AppDelegate.shared?.showMainWindow(selecting: item)
            },
            onOpenSettings: {
                isPresented = false
                AppDelegate.shared?.showMainWindow(selecting: .settings)
            }
        )
    }
}

/// Shared Notification Center list & timeline body used by both Bento Drawer and Menu Bar Popover.
private struct NotificationCenterBody: View {
    let showsBackButton: Bool
    let onBack: () -> Void
    let onSelectTarget: (MainWindowView.SidebarItem) -> Void
    let onOpenSettings: () -> Void

    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if showsBackButton {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(PharosColor.fill))
                    }
                    .buttonStyle(.plain)
                }

                Label(l10n.notificationCenterTitle, systemImage: "bell.fill")
                    .font(.system(size: 12.5, weight: .semibold))

                if notifier.unreadBadgeCount > 0 {
                    Text("\(notifier.unreadBadgeCount)")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(PharosColor.accent))
                }

                Spacer()

                if notifier.unreadBadgeCount > 0 {
                    Button(l10n.notificationMarkAllRead) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            notifier.markAllRead()
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 10.5))
                }

                if !notifier.history.records.isEmpty {
                    Button(l10n.notificationClearAll) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            notifier.clearHistory()
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                }

                Button(action: onOpenSettings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(l10n.settings)
            }
            .padding(.horizontal, showsBackButton ? 4 : 14)
            .padding(.vertical, showsBackButton ? 6 : 11)

            Divider()

            if notifier.activeInAppAlerts.isEmpty && notifier.history.records.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "checkmark.seal")
                        .font(.system(size: 24))
                        .foregroundStyle(PharosColor.success.opacity(0.8))
                    Text(l10n.notificationEmptyTitle)
                        .font(.system(size: 12, weight: .semibold))
                    Text(l10n.notificationEmptySubtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .padding(.horizontal, 16)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if !notifier.activeInAppAlerts.isEmpty {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(l10n.notificationActiveSection)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 4)

                                ForEach(notifier.activeInAppAlerts) { alert in
                                    activeRow(alert)
                                }
                            }
                        }

                        if !notifier.history.records.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(l10n.notificationHistorySection)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 4)

                                ForEach(notifier.history.records) { record in
                                    historyRow(record)
                                }
                            }
                        }
                    }
                    .padding(showsBackButton ? 6 : 12)
                    .pharosSlimScroller()
                }
                .frame(maxHeight: 340)
            }
        }
    }

    private func activeRow(_ alert: ActiveAlertBanner) -> some View {
        let tint: Color = alert.level == .critical ? PharosColor.error : (alert.level == .warning ? PharosColor.warning : PharosColor.accent)
        return Button {
            notifier.dismissInAppAlert(id: alert.id)
            onSelectTarget(alert.targetItem)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: alert.icon)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(tint.opacity(0.15)))

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(alert.title)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(PharosColor.textPrimary)
                    Text(alert.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(PharosColor.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint.opacity(0.08)))
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(tint.opacity(0.25), lineWidth: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func historyRow(_ record: NotificationRecord) -> some View {
        let tint: Color = record.isCritical ? PharosColor.error : PharosColor.accent
        return Button {
            notifier.markRead(id: record.id)
            onSelectTarget(Notifier.sidebarItem(for: record.targetKey))
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Circle()
                    .fill(record.isRead ? Color.clear : PharosColor.accent)
                    .frame(width: 6, height: 6)
                    .padding(.top, 6)

                Image(systemName: record.icon)
                    .font(.system(size: 11))
                    .foregroundStyle(record.isCritical ? PharosColor.error : .secondary)
                    .frame(width: 18, height: 18)
                    .padding(.top, 1)

                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(record.title)
                            .font(.system(size: 11.5, weight: record.isRead ? .medium : .semibold))
                            .foregroundStyle(PharosColor.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        TimelineView(.periodic(from: .now, by: 30)) { ctx in
                            Text(ageText(record.timestamp, now: ctx.date))
                                .font(.system(size: 9.5).monospacedDigit())
                                .foregroundStyle(.tertiary)
                        }
                    }
                    Text(record.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(PharosColor.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(record.isRead ? Color.clear : tint.opacity(0.05))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func ageText(_ date: Date, now: Date) -> String {
        if now.timeIntervalSince(date) < 30 {
            return l10n.notificationJustNow
        }
        return Format.relativeAge(date, now: now)
    }
}
