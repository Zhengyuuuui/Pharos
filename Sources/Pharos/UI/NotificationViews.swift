import SwiftUI
import PharosCore

// MARK: - Linear Sweep Border Animation

/// Sweeps a luminous gradient stroke along a pill perimeter on appearance, then settles into a crisp hairline.
private struct LinearSweepBorder: ViewModifier {
    let tint: Color
    let cornerRadius: CGFloat
    var lineWidth: CGFloat = 1.25

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepProgress: CGFloat = 0

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        content
            .overlay {
                ZStack {
                    shape.strokeBorder(tint.opacity(0.32), lineWidth: 0.75)

                    if !reduceMotion, sweepProgress > 0, sweepProgress < 1 {
                        let tail = max(0, sweepProgress - 0.34)
                        shape
                            .trim(from: tail, to: sweepProgress)
                            .stroke(
                                LinearGradient(
                                    colors: [tint.opacity(0.05), tint.opacity(0.95), .white.opacity(0.7)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                ),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .opacity(Double(1.0 - sweepProgress * 0.65))
                    }
                }
                .allowsHitTesting(false)
            }
            .onAppear {
                guard !reduceMotion else { return }
                sweepProgress = 0
                withAnimation(.easeInOut(duration: 0.90)) {
                    sweepProgress = 1.0
                }
            }
    }
}

private extension View {
    func linearSweepBorder(tint: Color, cornerRadius: CGFloat, lineWidth: CGFloat = 1.25) -> some View {
        modifier(LinearSweepBorder(tint: tint, cornerRadius: cornerRadius, lineWidth: lineWidth))
    }
}

// MARK: - Unified Floating Pill Model

struct FloatingPillItem: Identifiable {
    let id: String
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    let actionLabel: String
    let onAction: () -> Void
    let onDismiss: () -> Void
}

// MARK: - Main Window Floating Morphing Pill Overlay

/// Non-intrusive top-centered floating pill stack over `detailView` (zero layout shift).
struct FloatingNotificationPillOverlay: View {
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var updateStore = UpdateStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: MainWindowView.SidebarItem?
    @Binding var dismissedUpdateVersion: String?

    @State private var isExpanded = false
    @State private var appeared = false

    private var items: [FloatingPillItem] {
        var list = notifier.activeInAppAlerts.map { alert in
            FloatingPillItem(
                id: alert.id,
                icon: alert.icon,
                title: alert.title,
                subtitle: alert.subtitle,
                tint: alert.level == .critical ? PharosColor.error : PharosColor.warning,
                actionLabel: l10n.viewDetailsAction,
                onAction: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selection = alert.targetItem
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        notifier.dismissInAppAlert(id: alert.id)
                    }
                }
            )
        }
        if let manifest = updateStore.availableManifest, manifest.version != dismissedUpdateVersion {
            list.append(FloatingPillItem(
                id: "update:\(manifest.version)",
                icon: "sparkles",
                title: l10n.updateAvailable,
                subtitle: "v\(manifest.version)",
                tint: PharosColor.amber,
                actionLabel: l10n.updateNowAction,
                onAction: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selection = .settings
                    }
                },
                onDismiss: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        dismissedUpdateVersion = manifest.version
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
                if current.count == 1 || isExpanded {
                    ForEach(current) { item in
                        pillCard(item: item, extraCount: 0)
                            .transition(pillTransition)
                    }
                    if current.count > 1 {
                        Button {
                            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                                isExpanded = false
                            }
                        } label: {
                            Label(l10n.notificationCollapseStack, systemImage: "chevron.up")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PharosColor.textSecondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(.regularMaterial))
                                .overlay(Capsule().strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5))
                        }
                        .buttonStyle(.plain)
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    }
                } else {
                    ZStack(alignment: .top) {
                        // Ghosted rear card peeking beneath for stacked depth
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(.regularMaterial)
                            .frame(height: 36)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .strokeBorder(PharosColor.separator.opacity(0.45), lineWidth: 0.5)
                            )
                            .scaleEffect(0.95)
                            .offset(y: 6)
                            .opacity(0.68)

                        pillCard(item: current[0], extraCount: current.count - 1)
                    }
                    .transition(pillTransition)
                }
            }
            .frame(maxWidth: 540)
            .padding(.top, 12)
            .padding(.horizontal, 20)
            .scaleEffect(
                x: (appeared || reduceMotion) ? 1.0 : 0.88,
                y: (appeared || reduceMotion) ? 1.0 : 0.72,
                anchor: .top
            )
            .blur(radius: (appeared || reduceMotion) ? 0 : 4)
            .opacity(appeared ? 1.0 : 0)
            .onAppear {
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                        appeared = true
                    }
                }
            }
            .onChange(of: current.count) { _, count in
                if count <= 1 { isExpanded = false }
            }
        }
    }

    private var pillTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: .top).combined(with: .scale(scale: 0.90, anchor: .top)).combined(with: .opacity),
                removal: .scale(scale: 0.92, anchor: .top).combined(with: .opacity)
            )
    }

    private func pillCard(item: FloatingPillItem, extraCount: Int) -> some View {
        HStack(spacing: 9) {
            ZStack {
                Circle()
                    .fill(item.tint.opacity(0.15))
                    .frame(width: 24, height: 24)
                Image(systemName: item.icon)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(item.tint)
            }

            HStack(spacing: 5) {
                Text(item.title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(PharosColor.textPrimary)
                    .lineLimit(1)
                Text("·")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(PharosColor.textTertiary)
                Text(item.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(PharosColor.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if extraCount > 0 {
                Button {
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.80)) {
                        isExpanded = true
                    }
                } label: {
                    Text(l10n.notificationMoreCount(extraCount))
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .foregroundStyle(PharosColor.textSecondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(PharosColor.fill))
                }
                .buttonStyle(.plain)
            }

            Button(action: item.onAction) {
                Text(item.actionLabel)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(item.tint)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(item.tint.opacity(0.14)))
                    .overlay(Capsule().strokeBorder(item.tint.opacity(0.35), lineWidth: 0.5))
            }
            .buttonStyle(.plain)

            Button(action: item.onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(PharosColor.textTertiary)
                    .frame(width: 19, height: 19)
                    .background(Circle().fill(PharosColor.fill.opacity(0.65)))
            }
            .buttonStyle(.plain)
            .help(l10n.dismissBanner)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6.5)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
        )
        .linearSweepBorder(tint: item.tint, cornerRadius: 14)
        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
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
            .onChange(of: alerts.count) { _, count in
                if count <= 1 { isExpanded = false }
            }
        }
    }

    private func compactAlertCard(alert: ActiveAlertBanner, extraCount: Int) -> some View {
        let tint = alert.level == .critical ? PharosColor.error : PharosColor.warning
        return HStack(spacing: 6) {
            Button {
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
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(tint.opacity(0.10))
        )
        .linearSweepBorder(tint: tint, cornerRadius: 9, lineWidth: 1.0)
    }
}

// MARK: - Notification Center Bell & Popover

struct NotificationBellButton: View {
    enum Style {
        case sidebarCircle
        case popoverCompact
    }

    let style: Style
    var onNavigate: ((MainWindowView.SidebarItem) -> Void)? = nil

    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var showCenter = false

    private var hasCritical: Bool {
        notifier.activeInAppAlerts.contains(where: { $0.level == .critical })
    }

    private var badgeCount: Int {
        notifier.history.unreadCount + notifier.activeInAppAlerts.count
    }

    private var dotColor: Color {
        hasCritical ? PharosColor.error : PharosColor.accent
    }

    var body: some View {
        Button {
            showCenter.toggle()
        } label: {
            ZStack(alignment: .topTrailing) {
                if style == .sidebarCircle {
                    Image(systemName: badgeCount > 0 ? "bell.badge" : "bell")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(showCenter ? PharosColor.accent : PharosColor.textSecondary)
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(showCenter ? PharosColor.accent.opacity(0.14) : PharosColor.fill))
                        .overlay(Circle().stroke(showCenter ? PharosColor.accent.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5))
                } else {
                    Image(systemName: badgeCount > 0 ? "bell.badge" : "bell")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(showCenter ? PharosColor.accent : .secondary)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(showCenter ? PharosColor.accent.opacity(0.12) : Color.clear))
                }

                if badgeCount > 0 {
                    Circle()
                        .fill(dotColor)
                        .frame(width: 6.5, height: 6.5)
                        .offset(x: style == .sidebarCircle ? 0 : -1, y: style == .sidebarCircle ? 1 : 2)
                }
            }
        }
        .buttonStyle(.plain)
        .help(l10n.notificationCenterTitle)
        .popover(isPresented: $showCenter, arrowEdge: style == .sidebarCircle ? .top : .bottom) {
            NotificationCenterPopover(
                onSelectTarget: { item in
                    showCenter = false
                    if let onNavigate {
                        onNavigate(item)
                    } else {
                        AppDelegate.shared?.showMainWindow(selecting: item)
                    }
                },
                onOpenSettings: {
                    showCenter = false
                    if let onNavigate {
                        onNavigate(.settings)
                    } else {
                        AppDelegate.shared?.showMainWindow(selecting: .settings)
                    }
                }
            )
        }
    }
}

struct NotificationCenterPopover: View {
    let onSelectTarget: (MainWindowView.SidebarItem) -> Void
    let onOpenSettings: () -> Void

    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Label(l10n.notificationCenterTitle, systemImage: "bell.fill")
                    .font(.system(size: 12.5, weight: .semibold))

                if notifier.history.unreadCount > 0 {
                    Text("\(notifier.history.unreadCount)")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5.5)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(PharosColor.accent))
                }

                Spacer()

                if notifier.history.unreadCount > 0 {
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
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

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
                .padding(.vertical, 34)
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
                    .padding(12)
                    .pharosSlimScroller()
                }
                .frame(maxHeight: 320)
            }
        }
        .frame(width: 336)
    }

    private func activeRow(_ alert: ActiveAlertBanner) -> some View {
        let tint = alert.level == .critical ? PharosColor.error : PharosColor.warning
        return Button {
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
            .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(tint.opacity(0.28), lineWidth: 0.5))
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
