import AppKit
import SwiftUI
import PharosCore

enum ThermalStyle {
    static func color(_ celsius: Double) -> Color {
        celsius >= 95 ? .red : celsius >= 85 ? .orange : celsius >= 70 ? .yellow : .green
    }

    static func stateColor(_ s: ProcessInfo.ThermalState) -> Color {
        switch s {
        case .nominal: return .green
        case .fair: return .yellow
        case .serious: return .orange
        case .critical: return .red
        @unknown default: return .secondary
        }
    }

    static func temp(_ c: Double) -> String { String(format: "%.0f°C", c) }

    /// Battery → Energy Mode is the only Apple-supported way to raise fan
    /// headroom (High Power Mode, on supported models).
    static func openEnergySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }
}

/// Compact rows for the popover overview.
struct PopoverThermalSection: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        if let t = store.thermals {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(l10n.thermalTitle).font(.system(size: 12, weight: .semibold))
                    Spacer()
                    Text(l10n.thermalStateName(store.thermalState))
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(ThermalStyle.stateColor(store.thermalState))
                    Button {
                        AppDelegate.shared?.showMainWindow(selecting: .thermals)
                    } label: {
                        Text(l10n.manage).font(.system(size: 10))
                    }
                    .buttonStyle(.borderless)
                }
                HStack(spacing: 10) {
                    ForEach(t.fans) { f in
                        HStack(spacing: 4) {
                            Image(systemName: "fanblades").font(.system(size: 10)).foregroundStyle(.secondary)
                            Text(f.actualRPM > 0 ? "\(f.actualRPM)" : l10n.fanStopped)
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                        }
                        .help(l10n.fanName(f.index, of: t.fans.count))
                    }
                    Spacer()
                    ForEach([SensorGroup.cpu, .gpu], id: \.self) { g in
                        if let c = t.groups[g] {
                            HStack(spacing: 3) {
                                Text(l10n.sensorGroup(g)).font(.system(size: 10)).foregroundStyle(.secondary)
                                Text(ThermalStyle.temp(c))
                                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                                    .foregroundStyle(ThermalStyle.color(c))
                            }
                        }
                    }
                }
                FanControlStatusLine()
                if BatteryStore.shared.reading.hasBattery {
                    PopoverClamshellControlRow()
                }
            }
        }
    }
}

/// Main window page: system power, fans, temperatures, and fan control (when installed).
struct ThermalView: View {
    var showsTitle: Bool = true
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var battery = BatteryStore.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var hardwareProfile = ThermalHardwareProfile.readFast()
    @State private var hasLoadedFullHardware = false
    @State private var loadingHardwareSpecs = false

    private var statusLevel: PharosStatusIndicator.Level {
        switch store.thermalState {
        case .nominal: return .normal
        case .critical: return .critical
        default: return .warning
        }
    }

    var body: some View {
        PharosPage {
            PharosPageHeader(
                title: showsTitle ? l10n.thermalTitle : l10n.blockDescription(.thermals)
            ) {
                HStack(spacing: PharosSpacing.s) {
                    PharosStatusIndicator(
                        level: statusLevel,
                        text: l10n.thermalStateName(store.thermalState)
                    )
                    PharosActionButton(l10n.openEnergySettings, role: .standard) {
                        ThermalStyle.openEnergySettings()
                    }
                    .controlSize(.small)
                }
            }
        } content: {
            let powerSummary = SystemPowerSummary.evaluate(thermals: store.thermals, battery: battery.reading)

            if let t = store.thermals {
                FanSpeedometerClusterView()

                FanControlCard()

                if battery.reading.hasBattery {
                    ClamshellGuardCard()
                }

                if !t.groups.isEmpty || powerSummary.systemWatts != nil {
                    PharosSection(title: l10n.temperaturesTitle, systemImage: "thermometer.medium") {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: PharosSpacing.m), count: 4),
                            spacing: PharosSpacing.m
                        ) {
                            ForEach(SensorGroup.allCases, id: \.self) { g in
                                if let c = t.groups[g] {
                                    TempTile(
                                        group: g,
                                        celsius: c,
                                        hardware: hardwareProfile,
                                        isLoadingHardware: loadingHardwareSpecs,
                                        thermals: t
                                    )
                                }
                            }
                            if powerSummary.systemWatts != nil {
                                SystemPowerTile(summary: powerSummary)
                            }
                        }
                    }
                }
            } else {
                if battery.reading.hasBattery {
                    ClamshellGuardCard()
                }

                if powerSummary.systemWatts != nil {
                    PharosSection(title: l10n.temperaturesTitle, systemImage: "thermometer.medium") {
                        LazyVGrid(
                            columns: Array(repeating: GridItem(.flexible(), spacing: PharosSpacing.m), count: 4),
                            spacing: PharosSpacing.m
                        ) {
                            SystemPowerTile(summary: powerSummary)
                        }
                    }
                }

                PharosCard {
                    PharosEmptyState(
                        title: l10n.thermalUnavailable,
                        systemImage: "exclamationmark.triangle",
                        message: l10n.thermalReadNotice,
                        tint: PharosColor.warning
                    )
                }
            }

            PharosBanner(kind: .info, text: l10n.thermalReadNotice)
        }
        .onAppear {
            FanStore.shared.viewAppeared()
            FanStore.shared.refreshState()
            battery.refreshTelemetry()
        }
        .onDisappear {
            FanStore.shared.viewDisappeared()
        }
        .task {
            if !hasLoadedFullHardware && !loadingHardwareSpecs {
                loadingHardwareSpecs = true
                let loaded = await Task.detached(priority: .utility) {
                    ThermalHardwareProfile.readFull()
                }.value
                hardwareProfile = loaded
                hasLoadedFullHardware = true
                loadingHardwareSpecs = false
            }
        }
        .task {
            var tick = 0
            while !Task.isCancelled {
                await store.refreshThermals()
                if tick % 3 == 0 {
                    battery.refreshTelemetry()
                }
                tick += 1
                await Task.sleepSeconds(0.8)
            }
        }
    }
}

private typealias FanCard = ClassicFanBarCard

/// Shared tile container so all 8 cards in the Temperatures grid have identical dimensions and text alignment.
private struct SensorGridTile: View {
    let title: String
    let value: String
    let valueColor: Color
    let subtitle: String
    var hovering: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            Text(title)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textSecondary)
                .lineLimit(1)

            Text(value)
                .font(PharosFont.metricValue)
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .pharosNumericTextTransition()
                .animation(.easeInOut(duration: 0.2), value: value)

            Text(subtitle)
                .font(PharosFont.captionDigits)
                .foregroundStyle(PharosColor.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .truncationMode(.tail)
        }
        .padding(PharosSpacing.m)
        .frame(maxWidth: .infinity, minHeight: 84, maxHeight: 84, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(hovering ? PharosColor.fillHover : PharosColor.fill)
        )
    }
}

private struct TempTile: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var battery = BatteryStore.shared
    @ObservedObject private var l10n = L10n.shared
    let group: SensorGroup
    let celsius: Double
    let hardware: ThermalHardwareProfile
    let isLoadingHardware: Bool
    let thermals: ThermalSnapshot

    @State private var showingDetail = false
    @State private var hovering = false

    var body: some View {
        Button {
            showingDetail.toggle()
        } label: {
            SensorGridTile(
                title: l10n.sensorGroup(group),
                value: ThermalStyle.temp(celsius),
                valueColor: ThermalStyle.color(celsius),
                subtitle: l10n.tempTileStatus(celsius),
                hovering: hovering
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(l10n.sensorTapHint)
        .popover(isPresented: $showingDetail, arrowEdge: .bottom) {
            SensorHardwareDetailPopover(
                group: group,
                celsius: celsius,
                hardware: hardware,
                isLoadingFullProfile: isLoadingHardware,
                thermals: thermals,
                battery: battery.reading,
                systemMemory: store.system,
                startupVolume: store.volumes.first(where: { $0.kind == .startup }),
                thermalState: store.thermalState
            )
        }
    }
}

/// 8th tile inside the Temperatures grid, showing whole-machine power draw (W)
/// alongside the corresponding battery/energy consumption rate, with a click-to-inspect breakdown.
private struct SystemPowerTile: View {
    @ObservedObject private var l10n = L10n.shared
    let summary: SystemPowerSummary

    @State private var showingDetail = false
    @State private var hovering = false

    private var loadTint: Color {
        switch summary.loadLevel {
        case .low: return PharosColor.success
        case .moderate: return .cyan
        case .high: return PharosColor.warning
        case .peak: return PharosColor.error
        }
    }

    private var flowTint: Color {
        guard summary.hasBattery else { return PharosColor.accent }
        switch summary.powerFlow {
        case .passthrough: return .teal
        case .charging: return PharosColor.success
        case .supplementing: return PharosColor.warning
        case .onBattery: return PharosColor.amber
        }
    }

    var body: some View {
        let watts = summary.systemWatts ?? 0
        let wattsText = String(format: "%.1f W", watts)
        let compactDrain = l10n.systemPowerTileCompactDrain(summary, watts: watts)

        Button {
            showingDetail.toggle()
        } label: {
            SensorGridTile(
                title: l10n.systemPowerTileTitle,
                value: wattsText,
                valueColor: loadTint,
                subtitle: compactDrain,
                hovering: hovering
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(l10n.systemPowerTapHint)
        .popover(isPresented: $showingDetail, arrowEdge: .bottom) {
            detailPopover(watts: watts)
        }
    }

    private func detailPopover(watts: Double) -> some View {
        let whStr = String(format: "%.1f", watts)
        let inputStr = summary.adapterInputWatts.map { String(format: "%.1f", $0) }
        let mwhPerMin = summary.milliWattHoursPerMinute.map { Int($0.rounded()) }

        return VStack(alignment: .leading, spacing: PharosSpacing.m) {
            HStack(spacing: PharosSpacing.s) {
                Image(systemName: "bolt.fill")
                    .foregroundStyle(loadTint)
                Text(l10n.systemPowerCurrentTitle)
                    .font(PharosFont.sectionTitle)
                Spacer()
                PharosTag(text: l10n.systemPowerLoadLevel(summary.loadLevel), tint: loadTint)
            }

            Divider()

            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                SensorDetailRow(
                    label: l10n.systemPowerCurrentTitle,
                    value: "\(whStr) W",
                    note: [summary.sourceKind.map { l10n.systemPowerSourceName($0) }, mwhPerMin.map { l10n.systemPowerPerMinute($0) }]
                        .compactMap { $0 }
                        .joined(separator: " · "),
                    tint: loadTint
                )

                if summary.hasBattery {
                    let batImpact = batteryImpactDetail
                    SensorDetailRow(
                        label: l10n.batteryConsumptionTitle,
                        value: batImpact.value,
                        note: batImpact.note,
                        tint: flowTint
                    )

                    let equiv = equivalentDetail
                    SensorDetailRow(
                        label: l10n.equivalentConsumptionTitle,
                        value: equiv.value,
                        note: equiv.note,
                        tint: PharosColor.textPrimary
                    )
                } else {
                    SensorDetailRow(
                        label: l10n.powerFlowBadge(summary.powerFlow, hasBattery: false),
                        value: "\(whStr) Wh/h",
                        note: l10n.desktopEnergyRateDetail,
                        tint: PharosColor.textPrimary
                    )
                }
            }

            Divider()

            Text(l10n.energyEquivalenceCaption(
                whStr,
                adapterWatts: summary.adapterWatts,
                adapterInput: inputStr
            ))
            .font(PharosFont.captionDigits)
            .foregroundStyle(PharosColor.textTertiary)
        }
        .padding(PharosSpacing.l)
        .frame(width: 300)
    }

    private var batteryImpactDetail: (value: String, note: String) {
        let batW = String(format: "%.1f", summary.actualBatteryWatts)
        let rateStr = summary.actualBatteryRatePercentPerHour.map { String(format: "%.1f", $0) } ?? "0.0"
        let inputStr = summary.adapterInputWatts.map { String(format: "%.1f", $0) }
        let remWhStr = summary.remainingWh.map { String(format: "%.1f", $0) } ?? "—"
        let fullWhStr = summary.fullCapacityWh.map { String(format: "%.1f", $0) } ?? "—"

        switch summary.powerFlow {
        case .passthrough:
            return (l10n.batteryZeroDrainValue, l10n.batteryPassthroughDetail)
        case .charging:
            return (l10n.batteryChargingRateValue(batW), l10n.batteryChargingDetail(rateStr, adapterInput: inputStr))
        case .supplementing:
            return (l10n.batteryDischargingRateValue(batW), l10n.batterySupplementDetail(rateStr))
        case .onBattery:
            return (l10n.batteryDischargingRateValue(batW), l10n.batteryDischargingDetail(summary.batteryPercent, remWh: remWhStr, fullWh: fullWhStr))
        }
    }

    private var equivalentDetail: (value: String, note: String) {
        let pctStr = summary.equivalentDrainPercentPerHour.map {
            l10n.equivalentRateValue(String(format: "%.1f", $0))
        } ?? "—"
        let remWhStr = summary.remainingWh.map { String(format: "%.1f", $0) } ?? "—"
        let fullWhStr = summary.fullCapacityWh.map { String(format: "%.1f", $0) } ?? "—"

        if let mins = summary.estimatedRuntimeMinutes {
            let runtime = l10n.formatHoursMinutes(mins)
            let note = summary.powerFlow == .onBattery
                ? l10n.onBatteryRuntimeDetail(remWhStr, runtime: runtime)
                : l10n.equivalentUnpluggedDetail(remWhStr, runtime: runtime)
            return (pctStr, note)
        }
        return (pctStr, l10n.batteryCapacityDetail(summary.batteryPercent, remWh: remWhStr, fullWh: fullWhStr))
    }
}
