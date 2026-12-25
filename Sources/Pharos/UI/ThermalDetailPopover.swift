import SwiftUI
import PharosCore

struct SensorDetailRow: View {
    let label: String
    let value: String
    var note: String = ""
    var tint: Color = PharosColor.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                Text(label)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
                Spacer(minLength: PharosSpacing.s)
                Text(value)
                    .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(2)
            }
            if !note.isEmpty {
                Text(note)
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

struct SensorHardwareDetailPopover: View {
    @ObservedObject private var l10n = L10n.shared

    let group: SensorGroup
    let celsius: Double
    let hardware: ThermalHardwareProfile
    let isLoadingFullProfile: Bool
    let thermals: ThermalSnapshot
    let battery: BatteryReading
    let systemMemory: SystemMemoryStats?
    let startupVolume: DiskVolume?
    let thermalState: ProcessInfo.ThermalState

    var body: some View {
        let tempText = ThermalStyle.temp(celsius)
        let tempColor = ThermalStyle.color(celsius)

        VStack(alignment: .leading, spacing: PharosSpacing.m) {
            HStack(spacing: PharosSpacing.s) {
                Image(systemName: iconName)
                    .foregroundStyle(tempColor)
                Text(l10n.sensorGroup(group))
                    .font(PharosFont.sectionTitle)
                Spacer()
                PharosTag(text: "\(tempText) · \(l10n.tempTileStatus(celsius))", tint: tempColor)
            }

            Divider()

            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                rowsContent
            }

            Divider()

            Text(footerCaption(tempText: tempText))
                .font(PharosFont.captionDigits)
                .foregroundStyle(PharosColor.textTertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(PharosSpacing.l)
        .frame(width: 316)
    }

    private var iconName: String {
        switch group {
        case .cpu: return "cpu"
        case .gpu: return "display"
        case .memory: return "memorychip"
        case .ssd: return "internaldrive"
        case .battery: return "battery.75"
        case .power: return "bolt.fill"
        case .ambient: return "thermometer"
        }
    }

    @ViewBuilder
    private var rowsContent: some View {
        switch group {
        case .cpu:
            cpuRows
        case .gpu:
            gpuRows
        case .memory:
            memoryRows
        case .ssd:
            ssdRows
        case .battery:
            batteryRows
        case .power:
            powerRows
        case .ambient:
            ambientRows
        }
    }

    @ViewBuilder
    private var cpuRows: some View {
        SensorDetailRow(
            label: l10n.sensorHardwareChip,
            value: hardware.chipName,
            note: "\(hardware.machineName) (\(hardware.machineModel))",
            tint: PharosColor.textPrimary
        )
        SensorDetailRow(
            label: l10n.sensorCpuCores,
            value: l10n.sensorCoreSummary(
                total: hardware.cpuTotalCores,
                performance: hardware.cpuPerformanceCores,
                efficiency: hardware.cpuEfficiencyCores,
                logical: hardware.cpuLogicalCores
            ),
            note: "\(l10n.thermalStateTitle): \(l10n.thermalStateName(thermalState))",
            tint: ThermalStyle.stateColor(thermalState)
        )
        SensorDetailRow(
            label: l10n.sensorArchitecture,
            value: hardware.architecture,
            note: l10n.sensorPlatformLabel(arch: hardware.architecture, smc: hardware.smcEnvironment),
            tint: PharosColor.textSecondary
        )
    }

    @ViewBuilder
    private var gpuRows: some View {
        if hardware.gpus.isEmpty {
            SensorDetailRow(
                label: l10n.sensorGpuModel,
                value: isLoadingFullProfile ? l10n.loadingHardwareSpecs : hardware.chipName,
                note: "\(hardware.machineName) (\(hardware.machineModel))",
                tint: PharosColor.textSecondary
            )
        } else {
            ForEach(Array(hardware.gpus.enumerated()), id: \.offset) { idx, gpu in
                let label = hardware.gpus.count > 1 ? "\(l10n.sensorGpuModel) #\(idx + 1)" : l10n.sensorGpuModel
                let details = [
                    gpu.cores.map { l10n.sensorGpuCores($0) },
                    gpu.vram,
                    gpu.metalVersion,
                    gpu.vendor
                ]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: " · ")

                SensorDetailRow(
                    label: label,
                    value: gpu.name,
                    note: details,
                    tint: PharosColor.textPrimary
                )
            }
        }

        if let telemetry = thermals.gpuTelemetry {
            let clockNote = l10n.sensorGpuClockNote(
                coreMHz: telemetry.coreClockMHz,
                memMHz: telemetry.memoryClockMHz,
                utilPct: telemetry.utilizationPercent
            )
            if !clockNote.isEmpty {
                SensorDetailRow(
                    label: l10n.sensorGpuTelemetry,
                    value: telemetry.utilizationPercent.map { "\($0)%" } ?? (telemetry.coreClockMHz.map { "\($0) MHz" } ?? "—"),
                    note: clockNote,
                    tint: PharosColor.accent
                )
            }
        }
    }

    @ViewBuilder
    private var memoryRows: some View {
        let totalStr = systemMemory.map { ByteFormat.disk($0.total) } ?? "—"
        let specParts = [
            hardware.memoryDetail?.dimmType,
            hardware.memoryDetail?.speed,
            hardware.memoryDetail?.manufacturer,
            hardware.memoryDetail?.slotSummary,
        ]
        .compactMap { $0 }
        .filter { !$0.isEmpty }
        .joined(separator: " · ")

        SensorDetailRow(
            label: l10n.sensorMemoryCapacity,
            value: totalStr,
            note: specParts.isEmpty ? (isLoadingFullProfile ? l10n.loadingHardwareSpecs : hardware.chipName) : specParts,
            tint: PharosColor.textPrimary
        )

        if let mem = systemMemory {
            SensorDetailRow(
                label: l10n.sensorMemoryUsage,
                value: "\(Int((Double(mem.used) / Double(max(1, mem.total)) * 100).rounded()))%",
                note: l10n.sensorMemoryUsageLine(
                    used: ByteFormat.short(mem.used),
                    available: ByteFormat.short(mem.available),
                    swap: ByteFormat.short(mem.swapUsed)
                ),
                tint: mem.pressure == .critical ? PharosColor.error : (mem.pressure == .warning ? PharosColor.warning : PharosColor.success)
            )
        }
    }

    @ViewBuilder
    private var ssdRows: some View {
        let driveTitle = hardware.storageModel ?? startupVolume?.name ?? "Macintosh HD"
        let capNote: String = {
            var parts: [String] = []
            if let vol = startupVolume {
                parts.append("\(ByteFormat.disk(vol.used)) / \(ByteFormat.disk(vol.total))")
                if let conn = vol.connection { parts.append(conn) }
            }
            if let smartStatus = hardware.storageSmartStatus {
                parts.append(smartStatus)
            }
            return parts.joined(separator: " · ")
        }()

        SensorDetailRow(
            label: l10n.sensorStorageDrive,
            value: driveTitle,
            note: capNote.isEmpty && isLoadingFullProfile ? l10n.loadingHardwareSpecs : capNote,
            tint: PharosColor.textPrimary
        )

        if let smart = hardware.nvmeSmart {
            SensorDetailRow(
                label: l10n.sensorStorageSmart,
                value: "\(smart.healthRemainingPercent)%",
                note: l10n.sensorSmartDetail(
                    healthPct: smart.healthRemainingPercent,
                    hours: smart.powerOnHours,
                    read: ByteFormat.disk(smart.dataReadBytes),
                    written: ByteFormat.disk(smart.dataWrittenBytes)
                ),
                tint: smart.healthRemainingPercent >= 80 ? PharosColor.success : PharosColor.warning
            )
        }
    }

    @ViewBuilder
    private var batteryRows: some View {
        if battery.hasBattery {
            SensorDetailRow(
                label: l10n.sensorBatteryStatus,
                value: "\(battery.currentPercent)% · \(battery.healthPercent)%",
                note: l10n.sensorBatteryCycles(battery.cycleCount, maxMah: battery.maxCapacity, designMah: battery.designCapacity),
                tint: battery.health == .normal ? PharosColor.success : PharosColor.warning
            )
            let adapterNote = battery.adapterWatts.map { "\($0)W · \(String(format: "%.1f", battery.watts)) W" }
                ?? String(format: "%.1f W", battery.watts)
            SensorDetailRow(
                label: l10n.sensorPowerRail,
                value: l10n.powerFlowBadge(BatteryPowerFlow.classify(battery), hasBattery: true),
                note: adapterNote,
                tint: PharosColor.textSecondary
            )
        } else {
            SensorDetailRow(
                label: l10n.sensorBatteryStatus,
                value: "—",
                note: l10n.sensorPlatformLabel(arch: hardware.architecture, smc: hardware.smcEnvironment),
                tint: PharosColor.textSecondary
            )
        }
    }

    @ViewBuilder
    private var powerRows: some View {
        let powerSummary = SystemPowerSummary.evaluate(thermals: thermals, battery: battery)
        let wattsText = powerSummary.systemWatts.map { String(format: "%.1f W", $0) } ?? "—"
        let adapterText = battery.adapterWatts.map { "\($0)W" } ?? l10n.powerFlowBadge(powerSummary.powerFlow, hasBattery: battery.hasBattery)
        SensorDetailRow(
            label: l10n.sensorPowerRail,
            value: wattsText,
            note: [powerSummary.sourceKind.map { l10n.systemPowerSourceName($0) }, adapterText]
                .compactMap { $0 }
                .joined(separator: " · "),
            tint: PharosColor.accent
        )
        SensorDetailRow(
            label: l10n.sensorPlatformLabel(arch: hardware.architecture, smc: hardware.smcEnvironment),
            value: hardware.machineModel,
            note: "\(l10n.thermalStateTitle): \(l10n.thermalStateName(thermalState))",
            tint: PharosColor.textSecondary
        )
    }

    @ViewBuilder
    private var ambientRows: some View {
        SensorDetailRow(
            label: l10n.sensorMachinePlatform,
            value: "\(hardware.machineName) (\(hardware.machineModel))",
            note: "macOS \(hardware.osVersion)\(hardware.osBuild.isEmpty ? "" : " (\(hardware.osBuild))") · \(l10n.sensorPlatformLabel(arch: hardware.architecture, smc: hardware.smcEnvironment))",
            tint: PharosColor.textPrimary
        )
        SensorDetailRow(
            label: l10n.sensorFansSummary,
            value: "\(thermals.fans.count)",
            note: l10n.sensorFanSummaryText(thermals.fans),
            tint: PharosColor.textSecondary
        )
    }

    private func footerCaption(tempText: String) -> String {
        if group == .gpu, let src = thermals.gpuTelemetry?.source {
            let srcDesc = src == .ioAccelerator ? l10n.sensorGpuSourceIOAccelerator : l10n.sensorGpuSourceSMC
            return "\(l10n.sensorPopoverCaption(group, temp: tempText)) · \(srcDesc)"
        }
        return l10n.sensorPopoverCaption(group, temp: tempText)
    }
}
