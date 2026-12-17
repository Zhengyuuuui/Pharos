import SwiftUI
import PharosCore

/// Main window: whole-machine memory (Activity Monitor style) + top apps.
struct SystemMemoryView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared

    private let metricColumns = [GridItem(.adaptive(minimum: 150), spacing: PharosSpacing.l, alignment: .top)]

    var body: some View {
        PharosPage {
            HStack(alignment: .center) {
                Text(l10n.systemMemory).font(PharosFont.pageTitle)
                Spacer()
                if let s = store.system {
                    PharosStatusIndicator(level: Self.level(s.pressure),
                                          text: "\(l10n.pressure): \(l10n.pressureLabel(s.pressure))")
                }
            }
        } content: {
            if let s = store.system {
                PharosSection(title: l10n.overview, systemImage: "gauge.with.dots.needle.33percent") {
                    LazyVGrid(columns: metricColumns, alignment: .leading, spacing: PharosSpacing.l) {
                        PharosMetricValue(title: l10n.memoryUsed,
                                          value: ByteFormat.short(s.used),
                                          detail: "/ \(ByteFormat.short(s.total)) · \(Int((s.usedFraction * 100).rounded()))%",
                                          systemImage: "memorychip")
                        PharosMetricValue(title: l10n.availableMemory,
                                          value: ByteFormat.short(s.available),
                                          detail: "\(l10n.cachedReclaimable) \(ByteFormat.short(s.cachedFiles))",
                                          systemImage: "checkmark.circle")
                        PharosMetricValue(title: l10n.swapUsed,
                                          value: ByteFormat.short(s.swapUsed),
                                          detail: s.swapTotal > 0 ? "/ \(ByteFormat.short(s.swapTotal))" : nil,
                                          systemImage: "arrow.left.arrow.right")
                        PharosMetricValue(title: l10n.devProjects,
                                          value: ByteFormat.short(store.totalMemory),
                                          detail: s.used > 0 ? "\(Int((Double(store.totalMemory) / Double(s.used) * 100).rounded()))% \(l10n.shareOfSystem)" : nil,
                                          systemImage: "shippingbox")
                    }
                }

                PharosSection(title: l10n.physicalMemory, systemImage: "memorychip") {
                    MemoryCompositionBar(stats: s, height: 16)
                }

                PharosSection(title: l10n.memoryTrend, systemImage: "chart.xyaxis.line") {
                    Text(l10n.lastHour)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                } content: {
                    if store.history.samples.count < 2 {
                        CollectingHint()
                    } else {
                        SystemTrendChart(samples: store.history.samples, total: s.total)
                            .frame(height: 170)
                    }
                }
            } else {
                PharosCard {
                    ProgressView().frame(maxWidth: .infinity).padding(PharosSpacing.xxl)
                }
            }

            PharosSection(title: l10n.topApps, systemImage: "square.stack.3d.up") {
                TopAppsChart(apps: Array(store.apps.prefix(12)))
            }

            RunawayProcessDiagnosticsSection()

            MemoryBloatSectionView()
        }
    }

    private static func level(_ p: MemoryPressure) -> PharosStatusIndicator.Level {
        switch p {
        case .normal: return .normal
        case .warning: return .warning
        case .critical: return .critical
        }
    }
}

/// Main window: all dev ports at a glance + dev memory charts.
struct PortsOverviewView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    var onSelect: (Project) -> Void = { _ in }
    var onSelectFavorite: (Favorite) -> Void = { _ in }
    var onOpenSystemMemory: () -> Void = {}
    var onOpenThermals: () -> Void = {}

    @State private var runningFilter: RunningProjectsSlipsView.Filter = .all

    var body: some View {
        PharosPage {
            PharosPageHeader(title: l10n.portsOverview) {
                DashboardViewfinderHUD(
                    isExposedFilterActive: runningFilter == .exposed,
                    onToggleExposedFilter: {
                        withAnimation(.easeOut(duration: 0.16)) {
                            runningFilter = (runningFilter == .exposed) ? .all : .exposed
                        }
                    },
                    onOpenSystemMemory: onOpenSystemMemory,
                    onOpenThermals: onOpenThermals
                )
            }
        } content: {
            FavoritesLauncherView(onSelect: onSelectFavorite)

            if store.projects.isEmpty {
                PharosCard {
                    PharosEmptyState(
                        title: l10n.noProjects,
                        systemImage: "network.slash",
                        message: l10n.noProjectsDesc
                    )
                }
            } else {
                PharosSection(title: l10n.portMap, systemImage: "point.3.connected.trianglepath.dotted") {
                    PortDistributionView(projects: store.projects, onSelectProject: onSelect)
                }

                ProjectMemoryTreemapView(projects: store.projects)

                RunningProjectsSlipsView(
                    projects: store.projects,
                    filter: $runningFilter,
                    onSelect: onSelect
                )
            }
        }
    }
}

/// Compact HUD inline with the Dashboard title using the shared `pharosSurfaceCard`
/// squircle style (`PharosRadius.card`) so its corners and surface elevation match every card below.
private struct DashboardViewfinderHUD: View {
    @EnvironmentObject private var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared

    let isExposedFilterActive: Bool
    let onToggleExposedFilter: () -> Void
    let onOpenSystemMemory: () -> Void
    let onOpenThermals: () -> Void

    var body: some View {
        let devBytes = store.totalMemory
        let totalBytes = store.system?.total ?? 0
        let pct = totalBytes > 0 ? Int(((Double(devBytes) / Double(totalBytes)) * 100).rounded()) : 0
        let exposed = store.exposedPorts
        let projectCount = store.projects.count
        let portCount = store.totalPorts
        let pressure = store.system?.pressure
        let chipTemp = store.thermals?.peakChipTemperature
        let hasSystemPulse = (pressure != nil || chipTemp != nil)

        HStack(alignment: .center, spacing: PharosSpacing.xs) {
            ViewfinderHUDAction(
                helpText: totalBytes > 0
                    ? "\(l10n.telemetryDevMemory) \(ByteFormat.short(devBytes)) / \(ByteFormat.short(totalBytes)) · \(l10n.telemetryClickSystemMemory)"
                    : l10n.telemetryClickSystemMemory,
                action: onOpenSystemMemory
            ) {
                HStack(spacing: 4) {
                    Image(systemName: "memorychip")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(PharosColor.textSecondary)
                    Text(ByteFormat.short(devBytes))
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(PharosColor.textPrimary)
                        .contentTransition(.numericText())
                    if totalBytes > 0 {
                        Text("(\(pct)%)")
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(PharosColor.textTertiary)
                            .contentTransition(.numericText())
                    }
                }
            }

            hudDot

            Text(l10n.telemetryProjectsPorts(projectCount, portCount))
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(PharosColor.textSecondary)
                .lineLimit(1)
                .contentTransition(.numericText())
                .padding(.horizontal, 4)

            if exposed > 0 {
                hudDot

                ViewfinderHUDAction(
                    isActive: isExposedFilterActive,
                    activeTint: PharosColor.amber,
                    helpText: l10n.telemetryClickFilterExposed,
                    action: onToggleExposedFilter
                ) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(PharosColor.amber)
                            .frame(width: 5, height: 5)
                        Text(l10n.telemetryExposedCount(exposed))
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(PharosColor.amber)
                            .contentTransition(.numericText())
                    }
                }
            } else if portCount > 0 {
                hudDot

                HStack(spacing: 4) {
                    Circle()
                        .fill(PharosColor.success.opacity(0.85))
                        .frame(width: 5, height: 5)
                    Text(l10n.telemetryAllLocal)
                        .font(.system(size: 11))
                        .foregroundStyle(PharosColor.textTertiary)
                }
                .padding(.horizontal, 4)
                .help(l10n.localOnlyHelp)
            }

            if hasSystemPulse {
                hudDot
                systemPulseItem(pressure: pressure, chipTemp: chipTemp)
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, PharosSpacing.s + 2)
        .padding(.vertical, PharosSpacing.xs + 1)
        .pharosSurfaceCard()
    }

    @ViewBuilder
    private func systemPulseItem(pressure: MemoryPressure?, chipTemp: Double?) -> some View {
        let pressureColor: Color = {
            switch pressure {
            case .normal: return PharosColor.success
            case .warning: return PharosColor.warning
            case .critical: return PharosColor.error
            case nil: return PharosColor.textTertiary
            }
        }()

        let helpText: String = {
            let action = chipTemp != nil ? l10n.telemetryClickThermals : l10n.telemetryClickSystemMemory
            if let pressure {
                return "\(l10n.telemetryMemoryPressure(l10n.pressureLabel(pressure))) · \(action)"
            }
            return action
        }()

        ViewfinderHUDAction(
            helpText: helpText,
            action: {
                if chipTemp != nil {
                    onOpenThermals()
                } else {
                    onOpenSystemMemory()
                }
            }
        ) {
            HStack(spacing: 4) {
                Circle()
                    .fill(pressureColor)
                    .frame(width: 5, height: 5)
                if let temp = chipTemp {
                    Text(ThermalStyle.temp(temp))
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(temp >= 80 ? ThermalStyle.color(temp) : PharosColor.textPrimary)
                        .contentTransition(.numericText())
                } else if let pressure {
                    Text(l10n.pressureLabel(pressure))
                        .font(.system(size: 11.5, weight: pressure == .normal ? .regular : .medium))
                        .foregroundStyle(pressure == .normal ? PharosColor.textSecondary : pressureColor)
                }
            }
        }
    }

    private var hudDot: some View {
        Circle()
            .fill(PharosColor.textTertiary.opacity(0.45))
            .frame(width: 2.5, height: 2.5)
    }
}

/// Interactive phrase inside the Viewfinder HUD; concentric rounded-rect wash on hover or active filter.
private struct ViewfinderHUDAction<Label: View>: View {
    var isActive: Bool = false
    var activeTint: Color = PharosColor.accent
    var helpText: String = ""
    let action: () -> Void
    @ViewBuilder let label: Label

    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
        Button(action: action) {
            label
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background {
                    if isActive {
                        shape.fill(activeTint.opacity(0.14))
                    } else if hovering {
                        shape.fill(PharosColor.fill.opacity(0.65))
                    }
                }
                .overlay {
                    if isActive {
                        shape.strokeBorder(activeTint.opacity(0.42), lineWidth: 0.5)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(helpText)
        .onHover { hovering = $0 }
    }
}

struct StatCard: View {
    let title: String
    let value: String
    var detail: String? = nil
    let icon: String
    var tint: Color = .secondary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label(title, systemImage: icon)
                .font(.system(size: 11))
                .foregroundStyle(tint)
            Text(value)
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
                .contentTransition(.numericText())
                .animation(.easeInOut(duration: 0.25), value: value)
            if let detail {
                Text(detail)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous).fill(Color.primary.opacity(0.05)))
    }
}

private struct Section<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Spacer()
                if let trailing {
                    Text(trailing).font(.system(size: 10)).foregroundStyle(.tertiary)
                }
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

struct CollectingHint: View {
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.mini)
            Text(l10n.collectingHistory)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 80)
    }
}

// MARK: - Memory Bloated Daemons & Diagnostics Section

struct MemoryBloatSectionView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    @State private var showConfirmAll = false
    @State private var showConfirmDisableAIMedia = false
    @State private var targetDaemonToReclaim: KnownBloatedDaemon? = nil
    @State private var showAllMonitored = false
    @State private var isOperating = false

    var body: some View {
        let diagnosis = store.memoryDiagnosis
        let recommendedSet = Set(KnownBloatedDaemon.recommendedNotLaunchDaemons)
        let displayItems: [DaemonDiagnosisItem] = {
            if showAllMonitored {
                return diagnosis.items
            } else {
                return diagnosis.items.filter {
                    $0.isBloated || $0.isRunning || $0.isLaunchdDisabled || recommendedSet.contains($0.daemon)
                }
            }
        }()

        PharosSection(
            title: l10n.memoryBloatDiagnostics,
            systemImage: "cross.vial.fill"
        ) {
            HStack(spacing: PharosSpacing.s) {
                if !diagnosis.allRecommendedDisabled {
                    Button {
                        showConfirmDisableAIMedia = true
                    } label: {
                        Label(l10n.disableAllAIMediaAutostart, systemImage: "nosign")
                    }
                    .buttonStyle(.pharos)
                    .controlSize(.small)
                    .disabled(isOperating)
                } else {
                    Label(l10n.allAIMediaDisabledBadge, systemImage: "checkmark.shield.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(PharosColor.success)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(PharosColor.success.opacity(0.12)))
                }

                if diagnosis.hasBloat {
                    Button {
                        showConfirmAll = true
                    } label: {
                        Label(l10n.reclaimAllBloated, systemImage: "sparkles")
                    }
                    .buttonStyle(.pharosPrimary)
                    .controlSize(.small)
                    .disabled(isOperating)
                }

                Button {
                    Task {
                        isOperating = true
                        await store.refresh()
                        isOperating = false
                    }
                } label: {
                    Label(l10n.redetectDaemons, systemImage: "arrow.clockwise")
                }
                .buttonStyle(.pharos)
                .controlSize(.small)
                .disabled(isOperating)
            }
        } content: {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                // Banner
                if diagnosis.hasBloat {
                    HStack(spacing: PharosSpacing.m) {
                        Image(systemName: diagnosis.criticalCount > 0 ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(diagnosis.criticalCount > 0 ? PharosColor.error : PharosColor.warning)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.reclaimableMemoryBanner(ByteFormat.short(diagnosis.reclaimableBytes)))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(PharosColor.textPrimary)
                            Text(l10n.memoryBloatDiagnosticsDesc)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                        }

                        Spacer()
                    }
                    .padding(PharosSpacing.s + 2)
                    .background(
                        RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                            .fill((diagnosis.criticalCount > 0 ? PharosColor.error : PharosColor.warning).opacity(0.12))
                    )
                } else {
                    HStack(spacing: PharosSpacing.m) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(PharosColor.success)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 8) {
                                Text(l10n.allDaemonsHealthy)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(PharosColor.textPrimary)
                                if diagnosis.disabledCount > 0 {
                                    Text(l10n.disabledDaemonsCount(diagnosis.disabledCount))
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(PharosColor.success)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(PharosColor.success.opacity(0.14)))
                                }
                            }
                            Text(l10n.allDaemonsHealthyDesc)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                        }

                        Spacer()
                    }
                    .padding(PharosSpacing.s + 2)
                    .background(
                        RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                            .fill(PharosColor.success.opacity(0.1))
                    )
                }

                // Daemon list
                if !displayItems.isEmpty {
                    VStack(spacing: PharosSpacing.xs) {
                        ForEach(displayItems) { item in
                            DaemonRowView(item: item, isOperating: isOperating) {
                                targetDaemonToReclaim = item.daemon
                            } onToggleAutostart: {
                                Task {
                                    isOperating = true
                                    await store.toggleDaemonAutostart(item.daemon)
                                    isOperating = false
                                }
                            }
                            if item.id != displayItems.last?.id {
                                Divider().opacity(0.4)
                            }
                        }
                    }
                }

                // Expand / Collapse toggle
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showAllMonitored.toggle()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(showAllMonitored ? l10n.hideMonitoredDaemons : l10n.viewAllMonitoredDaemons(diagnosis.items.count))
                        Image(systemName: showAllMonitored ? "chevron.up" : "chevron.down")
                    }
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.accent)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .alert(l10n.confirmDisableAllAIMediaTitle, isPresented: $showConfirmDisableAIMedia) {
            Button(l10n.cancel, role: .cancel) {}
            Button(l10n.confirmDisableAllAIMediaButton, role: .destructive) {
                Task {
                    isOperating = true
                    await store.disableAllRecommendedDaemons()
                    isOperating = false
                }
            }
        } message: {
            Text(l10n.confirmDisableAllAIMediaDesc)
        }
        .alert(l10n.confirmReclaimAllTitle, isPresented: $showConfirmAll) {
            Button(l10n.cancel, role: .cancel) {}
            Button(l10n.confirmReclaimButton, role: .destructive) {
                Task {
                    isOperating = true
                    await store.reclaimAllBloatedDaemons()
                    isOperating = false
                }
            }
        } message: {
            Text(l10n.confirmReclaimDesc)
        }
        .alert(l10n.confirmReclaimTitle, isPresented: Binding(
            get: { targetDaemonToReclaim != nil },
            set: { if !$0 { targetDaemonToReclaim = nil } }
        )) {
            Button(l10n.cancel, role: .cancel) {}
            Button(l10n.confirmReclaimButton, role: .destructive) {
                if let d = targetDaemonToReclaim {
                    Task {
                        isOperating = true
                        await store.reclaimBloatedDaemon(d)
                        isOperating = false
                    }
                }
            }
        } message: {
            Text(l10n.confirmReclaimDesc)
        }
    }
}

private struct DaemonRowView: View {
    let item: DaemonDiagnosisItem
    let isOperating: Bool
    let onReclaim: () -> Void
    let onToggleAutostart: () -> Void

    @ObservedObject private var l10n = L10n.shared

    private var statusColor: Color {
        switch item.status {
        case .healthy: return PharosColor.success
        case .bloated: return PharosColor.warning
        case .critical: return PharosColor.error
        }
    }

    private var statusIcon: String {
        if item.isLaunchdDisabled && !item.isRunning {
            return "nosign"
        }
        switch item.status {
        case .healthy: return "checkmark.circle.fill"
        case .bloated: return "exclamationmark.triangle.fill"
        case .critical: return "xmark.octagon.fill"
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: PharosSpacing.m) {
            // Status Icon
            Image(systemName: statusIcon)
                .foregroundStyle(item.isLaunchdDisabled && !item.isRunning ? PharosColor.accent : statusColor)
                .font(.system(size: 13))
                .padding(.top, 2)

            // Info
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: PharosSpacing.xs + 2) {
                    Text(item.daemon.primaryName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(PharosColor.textPrimary)

                    Text(l10n.daemonCategory(item.daemon.category))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(PharosColor.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(PharosColor.fill))

                    if item.isRunning {
                        Text(item.processCount > 1 ? "\(item.processCount) proc" : "PID \(item.pids.first ?? 0)")
                            .font(.system(size: 10).monospacedDigit())
                            .foregroundStyle(PharosColor.textTertiary)
                    }

                    if item.isLaunchdDisabled {
                        HStack(spacing: 3) {
                            Image(systemName: "nosign")
                                .font(.system(size: 8.5, weight: .bold))
                            Text(l10n.notLaunchBadge)
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(PharosColor.success)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(PharosColor.success.opacity(0.14)))
                    }
                }

                Text(l10n.daemonDescription(item.daemon))
                    .font(.system(size: 11))
                    .foregroundStyle(PharosColor.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 6) {
                    Text(l10n.monitoredThreshold(ByteFormat.short(item.daemon.thresholdBytes)))
                        .font(.system(size: 10))
                        .foregroundStyle(PharosColor.textTertiary)
                    if item.status != .healthy {
                        Text("· \(l10n.daemonStatus(item.status))")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(statusColor)
                    }
                }
            }

            Spacer(minLength: PharosSpacing.s)

            // Right side: Memory badge & actions
            VStack(alignment: .trailing, spacing: PharosSpacing.xs) {
                Text(item.isRunning ? ByteFormat.short(item.memoryBytes) : "0 B")
                    .font(.system(size: 13, weight: .semibold).monospacedDigit())
                    .foregroundStyle(item.isBloated ? statusColor : (item.isRunning ? PharosColor.textPrimary : PharosColor.textTertiary))

                HStack(spacing: 6) {
                    if item.daemon.supportsLaunchdToggle {
                        Button(action: onToggleAutostart) {
                            HStack(spacing: 3) {
                                Image(systemName: item.isLaunchdDisabled ? "arrow.uturn.backward.circle" : "nosign")
                                    .font(.system(size: 9.5, weight: .semibold))
                                Text(item.isLaunchdDisabled ? l10n.autostartDisabled : l10n.disableAutostart)
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .foregroundStyle(item.isLaunchdDisabled ? PharosColor.accent : PharosColor.warning)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(
                                Capsule().fill(
                                    item.isLaunchdDisabled
                                        ? PharosColor.accent.opacity(0.12)
                                        : PharosColor.warning.opacity(0.14)
                                )
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isOperating)
                    }

                    if item.isRunning {
                        Button(action: onReclaim) {
                            Label(l10n.reclaimDaemon, systemImage: "arrow.counterclockwise")
                        }
                        .buttonStyle(item.isBloated ? .pharosDestructive : .pharos)
                        .controlSize(.mini)
                        .disabled(isOperating)
                    }
                }
            }
        }
        .padding(.vertical, PharosSpacing.xs)
    }
}
