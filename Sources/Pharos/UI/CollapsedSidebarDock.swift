import SwiftUI
import PharosCore

/// Slim floating vertical capsule icon dock shown on the left edge while viewing Dashboard.
/// Leaves the top-left native macOS traffic lights clear, and expands smoothly into the full
/// sidebar island whenever the user selects any other page.
struct CollapsedSidebarDock: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var battery = BatteryStore.shared
    @ObservedObject private var updateStore = UpdateStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @Binding var selection: MainWindowView.SidebarItem?
    @Binding var showNotificationCenter: Bool
    @Binding var showInspector: Bool
    let isWideScreen: Bool

    var body: some View {
        let isDark = colorScheme == .dark
        let memoryAlert = notifier.activeInAppAlerts.first(where: { $0.id == "memory" || $0.id == "bloat" })
        let diskAlert = notifier.activeInAppAlerts.first(where: { $0.id == "disk" })
        let thermalAlert = notifier.activeInAppAlerts.first(where: { $0.id == "thermal" })

        VStack(spacing: 0) {
            // Reserve top-left clearance so native macOS traffic lights float unobstructed.
            Spacer(minLength: 48)
                .frame(maxHeight: 54)

            Spacer(minLength: 6)

            // Centered floating vertical capsule navigation dock
            VStack(spacing: 4) {
                dockButton(
                    icon: "square.grid.2x2",
                    title: l10n.dashboard,
                    isSelected: selection == .portsOverview || selection == nil
                ) {
                    selection = .portsOverview
                }

                dockDivider

                dockButton(
                    icon: "memorychip",
                    title: l10n.systemMemory,
                    alertColor: alertColor(memoryAlert),
                    isSelected: selection == .systemMemory
                ) {
                    selection = .systemMemory
                }

                dockButton(
                    icon: "internaldrive",
                    title: l10n.diskUsage,
                    alertColor: alertColor(diskAlert),
                    isSelected: selection == .diskUsage
                ) {
                    selection = .diskUsage
                }

                if battery.reading.hasBattery {
                    dockButton(
                        icon: "battery.100.bolt",
                        title: l10n.batteryTitle,
                        isSelected: selection == .battery
                    ) {
                        selection = .battery
                    }
                }

                dockButton(
                    icon: "fanblades",
                    title: l10n.thermalTitle,
                    alertColor: alertColor(thermalAlert),
                    isSelected: selection == .thermals
                ) {
                    selection = .thermals
                }

                dockButton(
                    icon: "shippingbox",
                    title: l10n.packagesTitle,
                    isSelected: selection == .packages
                ) {
                    selection = .packages
                }

                dockButton(
                    icon: "network",
                    title: l10n.browsersAndNetwork,
                    isSelected: selection == .browsersAndNetwork
                ) {
                    selection = .browsersAndNetwork
                }

                dockButton(
                    icon: "bubble.left.and.text.bubble.right",
                    title: l10n.agentChats,
                    isSelected: selection == .agentChats
                ) {
                    selection = .agentChats
                }

                dockButton(
                    icon: "trash",
                    title: l10n.diskCleanup,
                    isSelected: selection == .diskCleanup
                ) {
                    selection = .diskCleanup
                }

                dockButton(
                    icon: "slider.horizontal.3",
                    title: l10n.customizeTitle,
                    isSelected: selection == .customize
                ) {
                    selection = .customize
                }

                dockDivider

                dockButton(
                    icon: "gearshape",
                    title: l10n.settings,
                    alertColor: updateStore.availableManifest != nil ? PharosColor.amber : nil,
                    isSelected: selection == .settings
                ) {
                    selection = .settings
                }
            }
            .padding(.vertical, 7)
            .padding(.horizontal, 6)
            .background {
                let capsule = Capsule(style: .continuous)
                capsule
                    .fill(PharosColor.surface)
                    .shadow(
                        color: Color.black.opacity(isDark ? 0.42 : 0.075),
                        radius: isDark ? 12 : 10,
                        x: 0,
                        y: 4
                    )
                    .overlay {
                        capsule.strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDark ? 0.16 : 0.90),
                                    PharosColor.separator.opacity(isDark ? 0.42 : 0.32)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.65
                        )
                    }
            }

            Spacer(minLength: 10)

            // Compact bottom utility orb: Notification Center + optional quick refresh
            VStack(spacing: 8) {
                utilityOrb(
                    icon: notifier.activeInAppAlerts.isEmpty ? "bell" : "bell.badge.fill",
                    help: l10n.notificationCenterTitle,
                    isActive: showNotificationCenter,
                    accentDot: notifier.activeInAppAlerts.isEmpty ? nil : PharosColor.amber
                ) {
                    if reduceMotion {
                        showNotificationCenter.toggle()
                    } else {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                            showNotificationCenter.toggle()
                        }
                    }
                }
            }
            .padding(.bottom, 12)
        }
        .frame(width: 60)
        .frame(maxHeight: .infinity)
    }

    private var dockDivider: some View {
        Rectangle()
            .fill(PharosColor.separator.opacity(0.32))
            .frame(width: 18, height: 0.5)
            .padding(.vertical, 2)
    }

    private func alertColor(_ alert: ActiveAlertBanner?) -> Color? {
        guard let alert else { return nil }
        return alert.level == .critical ? PharosColor.error : PharosColor.warning
    }

    private func dockButton(
        icon: String,
        title: String,
        alertColor: Color? = nil,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        CollapsedDockIconButton(
            icon: icon,
            title: title,
            alertColor: alertColor,
            isSelected: isSelected,
            action: action
        )
    }

    private func utilityOrb(
        icon: String,
        help: String,
        isActive: Bool,
        accentDot: Color?,
        action: @escaping () -> Void
    ) -> some View {
        CollapsedDockIconButton(
            icon: icon,
            title: help,
            alertColor: accentDot,
            isSelected: isActive,
            standaloneOrb: true,
            action: action
        )
    }
}

private struct CollapsedDockIconButton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let icon: String
    let title: String
    var alertColor: Color? = nil
    let isSelected: Bool
    var standaloneOrb: Bool = false
    let action: () -> Void

    @State private var hovering = false

    private let size: CGFloat = 34

    var body: some View {
        let isDark = colorScheme == .dark

        Button(action: action) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(discFill(isDark: isDark))
                    .overlay {
                        if isSelected || standaloneOrb {
                            Circle().strokeBorder(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(isDark ? 0.24 : 0.95),
                                        PharosColor.separator.opacity(isDark ? 0.45 : 0.34)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: isSelected ? 0.8 : 0.55
                            )
                        }
                    }
                    .shadow(
                        color: (isSelected || standaloneOrb)
                            ? Color.black.opacity(isDark ? 0.34 : 0.085)
                            : .clear,
                        radius: isSelected ? 4.5 : 4,
                        x: 0,
                        y: 1.5
                    )
                    .overlay {
                        Image(systemName: icon)
                            .font(.system(size: 13.5, weight: isSelected ? .semibold : .medium))
                            .foregroundStyle(iconColor)
                    }

                if let alertColor {
                    Circle()
                        .fill(alertColor)
                        .frame(width: 6.5, height: 6.5)
                        .overlay(Circle().strokeBorder(PharosColor.surface, lineWidth: 1.2))
                        .offset(x: -2, y: 2)
                }
            }
            .frame(width: size, height: size)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(title)
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onHover { isOver in
            if reduceMotion {
                hovering = isOver
            } else {
                withAnimation(.easeOut(duration: 0.14)) {
                    hovering = isOver
                }
            }
        }
    }

    private var iconColor: Color {
        if isSelected {
            return PharosColor.textPrimary
        }
        return hovering ? PharosColor.textPrimary : PharosColor.textSecondary
    }

    private func discFill(isDark: Bool) -> Color {
        if isSelected {
            return isDark ? PharosColor.fillPressed : PharosColor.surface
        }
        if standaloneOrb {
            return hovering ? PharosColor.fill : PharosColor.surface
        }
        if hovering {
            return PharosColor.fill.opacity(isDark ? 0.78 : 0.65)
        }
        return isDark ? PharosColor.fill.opacity(0.28) : Color.clear
    }
}
