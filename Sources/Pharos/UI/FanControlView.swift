import SwiftUI
import PharosCore

/// Thermal page card: install the helper, then pick macOS / fixed RPM / max.
struct FanControlCard: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var fan = FanStore.shared
    @ObservedObject private var l10n = L10n.shared

    private enum Mode: Hashable { case system, curve, fixed, max }

    var body: some View {
        let fans = store.thermals?.fans ?? []
        let minRPM = fans.map(\.minRPM).max() ?? 1200
        let maxRPM = max(minRPM + 100, fans.map(\.maxRPM).min() ?? 6000)
        PharosCard {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                HStack {
                    Label(l10n.fanControlTitle, systemImage: "slider.horizontal.3")
                        .font(PharosFont.rowLabel)
                    Spacer()
                    if fan.busy || fan.applyPhase == .switching { ProgressView().controlSize(.small) }
                    if fan.helper != .notInstalled { uninstallButton }
                }

                if let message = fan.errorMessage {
                    PharosBanner(kind: .error, text: message) {
                        IconButton(systemImage: "xmark", help: l10n.dismiss) { fan.errorMessage = nil }
                    }
                }

                if fan.helperNeedsUpdate {
                    PharosBanner(kind: .warning, text: l10n.fanHelperNeedsUpdateNotice) {
                        Button(l10n.fanUpdateHelper) { fan.install() }
                            .buttonStyle(.pharosPrimary)
                            .controlSize(.small)
                            .disabled(fan.busy)
                    }
                }

                switch fan.helper {
                case .notInstalled:
                    Text(l10n.fanControlIntro).font(PharosFont.caption).foregroundStyle(PharosColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(l10n.fanInstall) { fan.install() }
                        .buttonStyle(.pharosPrimary)
                        .controlSize(.small)
                        .disabled(fan.busy)
                case .connecting:
                    HStack(spacing: PharosSpacing.s) {
                        ProgressView().controlSize(.small)
                        Text(l10n.fanConnecting)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                    }
                case .notResponding:
                    HStack(spacing: PharosSpacing.s) {
                        Label(l10n.fanConnectionLost, systemImage: "exclamationmark.triangle")
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: PharosSpacing.s)
                        Button(l10n.fanRetryConnection) { fan.retryConnection() }
                            .buttonStyle(.pharos)
                            .controlSize(.small)
                    }
                case .ready:
                    Picker("", selection: Binding(get: { mode }, set: { set($0) })) {
                        Text(l10n.fanModeSystem).tag(Mode.system)
                        Text(l10n.fanModeCurve).tag(Mode.curve)
                        Text(l10n.fanModeFixed).tag(Mode.fixed)
                        Text(l10n.fanModeMax).tag(Mode.max)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    if fan.applyPhase == .switching {
                        HStack(spacing: PharosSpacing.xs + 2) {
                            ProgressView().controlSize(.mini)
                            Text(fan.desiredRequest == .system ? l10n.fanRestoringSystemStatus : l10n.fanTakingOverStatus)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.accent)
                        }
                    } else if fan.applyPhase == .confirmed, fan.confirmedRequest != .system {
                        HStack(spacing: PharosSpacing.xs + 2) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(PharosColor.success)
                            Text(l10n.fanConfirmedStatus(modeLabel(fan.confirmedRequest)))
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                        }
                    }

                    if mode == .curve {
                        HStack(alignment: .top, spacing: PharosSpacing.s) {
                            Image(systemName: "wave.3.forward")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(PharosColor.accent)
                                .frame(width: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l10n.fanModeCurve)
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(l10n.fanCurveIntro)
                                    .font(PharosFont.caption)
                                    .foregroundStyle(PharosColor.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(PharosSpacing.s)
                        .background(
                            RoundedRectangle(cornerRadius: PharosRadius.small, style: .continuous)
                                .fill(PharosColor.fill.opacity(0.4))
                        )
                    }

                    if mode == .fixed {
                        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                            HStack(spacing: PharosSpacing.s) {
                                Slider(
                                    value: Binding(
                                        get: { Double(fan.fixedRPM) },
                                        set: { fan.fixedRPM = min(max(Int(($0 / 100).rounded()) * 100, minRPM), maxRPM) }
                                    ),
                                    in: Double(minRPM)...Double(maxRPM),
                                    onEditingChanged: { isEditing in
                                        if !isEditing {
                                            fan.apply(.fixed(rpm: fan.fixedRPM))
                                        }
                                    }
                                )
                                Text("\(fan.fixedRPM) rpm").font(PharosFont.captionDigits)
                                    .frame(width: 80, alignment: .trailing)
                                Button(l10n.fanApply) { fan.apply(.fixed(rpm: fan.fixedRPM)) }
                                    .buttonStyle(.pharosPrimary)
                                    .controlSize(.small)
                                    .disabled(fan.busy || fan.desiredRequest == .fixed(rpm: fan.fixedRPM))
                            }
                            Text(l10n.fanFixedIntro)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                        .onAppear { fan.fixedRPM = min(max(fan.fixedRPM, minRPM), maxRPM) }
                    }
                    if fan.desiredRequest == .curve && fan.overheating {
                        Label(l10n.fanOverheat, systemImage: "flame.fill").font(PharosFont.caption).foregroundStyle(PharosColor.error)
                    }
                    if fan.unsupported || fan.applyPhase == .rejectedReleased {
                        Label(l10n.fanTakeoverRejected, systemImage: "nosign")
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.warning)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(l10n.fanSafety).font(PharosFont.caption).foregroundStyle(PharosColor.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .onAppear {
            fan.viewAppeared()
            fan.refreshState()
        }
        .onDisappear {
            fan.viewDisappeared()
        }
    }

    private var mode: Mode {
        switch fan.desiredRequest {
        case .system: return .system
        case .curve: return .curve
        case .fixed: return .fixed
        case .max: return .max
        }
    }

    private func modeLabel(_ req: FanRequest) -> String {
        switch req {
        case .system: return l10n.fanModeSystem
        case .curve: return l10n.fanModeCurve
        case .max: return l10n.fanModeMax
        case .fixed(let rpm): return "\(rpm) rpm"
        }
    }

    private func set(_ m: Mode) {
        switch m {
        case .system: fan.apply(.system)
        case .curve: fan.apply(.curve)
        case .max: fan.apply(.max)
        case .fixed: fan.apply(.fixed(rpm: fan.fixedRPM))
        }
        Task {
            try? await Task.sleep(for: .milliseconds(150))
            await store.refreshThermals()
        }
    }

    private var uninstallButton: some View {
        PharosConfirmButton(
            title: l10n.fanUninstall,
            confirmTitle: l10n.confirm
        ) {
            fan.uninstall()
        }
    }
}

/// One-line status in the popover when Pharos is holding the fans.
struct FanControlStatusLine: View {
    @ObservedObject private var fan = FanStore.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let isCurveOverheat = (fan.desiredRequest == .curve && fan.overheating)
        if fan.helper == .ready, fan.desiredRequest != .system || fan.confirmedRequest != .system {
            HStack(spacing: 6) {
                Image(systemName: isCurveOverheat ? "flame.fill" : "fanblades.fill")
                    .foregroundStyle(isCurveOverheat ? .red : (fan.applyPhase == .switching ? PharosColor.accent : .orange))
                Text(isCurveOverheat ? l10n.fanOverheat : label)
                    .font(.system(size: 10))
                    .lineLimit(2)
                Spacer()
                if !isCurveOverheat && fan.desiredRequest != .system {
                    Button(l10n.fanModeSystem) { fan.apply(.system) }
                        .buttonStyle(.borderless)
                        .font(.system(size: 10))
                }
            }
        }
    }

    private var label: String {
        if fan.applyPhase == .switching {
            return fan.desiredRequest == .system ? l10n.fanRestoringSystemStatus : l10n.fanTakingOverStatus
        }
        switch fan.confirmedRequest != .system ? fan.confirmedRequest : fan.desiredRequest {
        case .system: return ""
        case .curve: return "\(l10n.fanHeld) · \(l10n.fanModeCurve)"
        case .max: return "\(l10n.fanHeld) · \(l10n.fanModeMax)"
        case .fixed(let rpm): return "\(l10n.fanHeld) · \(rpm) rpm"
        }
    }
}

/// Minimal one-line toggle row in the menu-bar popover for Clamshell Keep Awake.
struct PopoverClamshellControlRow: View {
    @ObservedObject private var fan = FanStore.shared
    @ObservedObject private var l10n = L10n.shared

    private var helperReady: Bool {
        fan.helper == .ready && !fan.helperNeedsUpdate
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(fan.clamshellEnabled ? PharosColor.success : PharosColor.textTertiary.opacity(0.45))
                    .frame(width: 6, height: 6)

                Text(l10n.clamshellPopoverToggle)
                    .font(.system(size: 11, weight: .medium))

                Spacer()

                if fan.clamshellEnabled {
                    Text("\(Int(fan.clamshellThermalAbort.rounded()))°C · \(fan.clamshellBatteryFloor)%")
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if helperReady {
                    Toggle("", isOn: Binding(
                        get: { fan.clamshellEnabled },
                        set: { fan.setClamshell(enabled: $0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.mini)
                    .labelsHidden()
                    .disabled(fan.busy)
                } else if fan.helper == .connecting {
                    ProgressView().controlSize(.mini)
                } else {
                    Button {
                        AppDelegate.shared?.showMainWindow(selecting: .thermals)
                    } label: {
                        Text(l10n.clamshellNeedsHelperHint)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(PharosColor.accent)
                    }
                    .buttonStyle(.borderless)
                }
            }

            if let abort = fan.lastClamshellAbort {
                Button {
                    AppDelegate.shared?.showMainWindow(selecting: .thermals)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 9))
                        Text(abortSummary(abort))
                            .font(.system(size: 10))
                            .lineLimit(1)
                    }
                    .foregroundStyle(PharosColor.error)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(.top, 2)
    }

    private func abortSummary(_ abort: ClamshellAbortReason) -> String {
        switch abort {
        case .thermalRunaway(let c):
            return l10n.clamshellAbortThermalMsg(Int(c.rounded()))
        case .lowBattery(let p):
            return l10n.clamshellAbortBatteryMsg(p)
        case .heartbeatTimeout:
            return l10n.clamshellAbortHeartbeatMsg
        }
    }
}

/// Clean macOS Settings-style card for lid-closed operation and hardware cutoffs.
struct ClamshellGuardCard: View {
    @ObservedObject private var fan = FanStore.shared
    @ObservedObject private var l10n = L10n.shared

    @State private var scrubbingThermal: Int? = nil
    @State private var scrubbingBattery: Int? = nil

    private var helperReady: Bool {
        fan.helper == .ready && !fan.helperNeedsUpdate
    }

    var body: some View {
        PharosCard {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                // Hero Toggle Header
                HStack(spacing: PharosSpacing.m) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill((fan.clamshellEnabled ? PharosColor.accent : PharosColor.fill).opacity(fan.clamshellEnabled ? 0.14 : 0.7))
                            .frame(width: 32, height: 32)
                        Image(systemName: "laptopcomputer")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(fan.clamshellEnabled ? PharosColor.accent : PharosColor.textSecondary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: PharosSpacing.s) {
                            Text(l10n.clamshellTitle)
                                .font(PharosFont.rowLabel)
                            if fan.clamshellEnabled {
                                PharosTag(text: l10n.clamshellActiveBadge, tint: PharosColor.success)
                            }
                        }
                        Text(l10n.clamshellIntro)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                            .lineLimit(2)
                    }

                    Spacer(minLength: PharosSpacing.s)

                    if helperReady {
                        Toggle("", isOn: Binding(
                            get: { fan.clamshellEnabled },
                            set: { fan.setClamshell(enabled: $0) }
                        ))
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .disabled(fan.busy)
                    } else if fan.helper == .connecting {
                        ProgressView().controlSize(.small)
                    } else if fan.helper == .notInstalled {
                        Button(l10n.fanInstall) { fan.install() }
                            .buttonStyle(.pharosPrimary)
                            .controlSize(.small)
                            .disabled(fan.busy)
                    } else if fan.helperNeedsUpdate {
                        Button(l10n.fanUpdateHelper) { fan.install() }
                            .buttonStyle(.pharosPrimary)
                            .controlSize(.small)
                            .disabled(fan.busy)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: fan.clamshellEnabled)

                if let abort = fan.lastClamshellAbort {
                    PharosBanner(kind: .error, text: abortMessage(abort)) {
                        IconButton(systemImage: "xmark", help: l10n.dismiss) {
                            fan.dismissClamshellAbort()
                        }
                    }
                }

                PharosListDivider()

                // Proactive Fan Cooling Toggle Row
                HStack(spacing: PharosSpacing.s) {
                    Image(systemName: "fanblades")
                        .font(.system(size: 13))
                        .foregroundStyle(PharosColor.textSecondary)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(l10n.clamshellProactiveFanTitle)
                            .font(PharosFont.rowLabel)
                        Text(l10n.clamshellProactiveFanDesc)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                    }
                    Spacer()
                    Toggle("", isOn: $fan.clamshellProactiveFan)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
                .disabled(!helperReady)
                .opacity(helperReady ? 1.0 : 0.55)

                PharosListDivider()

                // Thermal Cutoff Vertical Clock-Drum Wheel
                let thermalRange = fan.clamshellThermalMin...fan.clamshellThermalMax
                let thermalMajor = (thermalRange.upperBound - thermalRange.lowerBound) >= 12 ? 4 : 2
                let displayedThermal = scrubbingThermal ?? min(max(Int(fan.clamshellThermalAbort.rounded()), thermalRange.lowerBound), thermalRange.upperBound)
                HStack(spacing: PharosSpacing.s) {
                    Image(systemName: "thermometer.medium")
                        .font(.system(size: 13))
                        .foregroundStyle(PharosColor.textSecondary)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.clamshellThermalAbortLabel)
                            .font(PharosFont.rowLabel)
                        Text(l10n.clamshellThermalAbortDesc(displayedThermal))
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                    }
                    Spacer()
                    VerticalMechanicalWheel(
                        value: Binding(
                            get: { min(max(Int(fan.clamshellThermalAbort.rounded()), thermalRange.lowerBound), thermalRange.upperBound) },
                            set: { fan.clamshellThermalAbort = Double($0) }
                        ),
                        range: thermalRange,
                        majorStep: thermalMajor,
                        unit: "°C",
                        accentColor: PharosColor.warning,
                        isDisabled: !helperReady,
                        onScrubChange: { scrubbingThermal = $0 }
                    )
                }
                .opacity(helperReady ? 1.0 : 0.55)

                PharosListDivider()

                // Battery Cutoff Vertical Clock-Drum Wheel
                let batteryRange = fan.clamshellBatteryMin...fan.clamshellBatteryMax
                let batteryMajor = (batteryRange.upperBound - batteryRange.lowerBound) >= 20 ? 5 : 2
                let displayedBattery = scrubbingBattery ?? min(max(fan.clamshellBatteryFloor, batteryRange.lowerBound), batteryRange.upperBound)
                HStack(spacing: PharosSpacing.s) {
                    Image(systemName: "battery.25")
                        .font(.system(size: 13))
                        .foregroundStyle(PharosColor.textSecondary)
                        .frame(width: 18)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.clamshellBatteryFloorLabel)
                            .font(PharosFont.rowLabel)
                        Text(l10n.clamshellBatteryFloorDesc(displayedBattery))
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                    }
                    Spacer()
                    VerticalMechanicalWheel(
                        value: Binding(
                            get: { min(max(fan.clamshellBatteryFloor, batteryRange.lowerBound), batteryRange.upperBound) },
                            set: { fan.clamshellBatteryFloor = $0 }
                        ),
                        range: batteryRange,
                        majorStep: batteryMajor,
                        unit: "%",
                        accentColor: PharosColor.success,
                        isDisabled: !helperReady,
                        onScrubChange: { scrubbingBattery = $0 }
                    )
                }
                .opacity(helperReady ? 1.0 : 0.55)
            }
        }
        .onAppear {
            fan.viewAppeared()
            fan.refreshState()
        }
        .onDisappear {
            fan.viewDisappeared()
        }
    }

    private func abortMessage(_ abort: ClamshellAbortReason) -> String {
        switch abort {
        case .thermalRunaway(let c):
            return l10n.clamshellAbortThermalMsg(Int(c.rounded()))
        case .lowBattery(let p):
            return l10n.clamshellAbortBatteryMsg(p)
        case .heartbeatTimeout:
            return l10n.clamshellAbortHeartbeatMsg
        }
    }
}
