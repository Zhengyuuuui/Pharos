import SwiftUI
import PharosCore

/// Unified diagnostics panel for both high-CPU and high-memory runaway processes,
/// surfaced inside "System Memory".
struct RunawayProcessDiagnosticsSection: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var notifier = Notifier.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let report = store.cpuDiagnosis ?? .nominal
        let config = notifier.watchdog

        PharosSection(
            title: l10n.cpuDiagnosticsTitle,
            systemImage: "cpu"
        ) {
            HStack(spacing: PharosSpacing.s) {
                PharosTag(
                    text: config.autoKillEnabled ? l10n.watchdogGuardOnTag : l10n.watchdogGuardOffTag,
                    tint: config.autoKillEnabled ? PharosColor.success : PharosColor.textSecondary
                )

                Toggle("", isOn: Binding(
                    get: { notifier.watchdog.autoKillEnabled },
                    set: { enabled in
                        notifier.watchdog.autoKillEnabled = enabled
                        store.refreshWatchdogSchedule()
                    }
                ))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()

                Button {
                    WindowRouter.shared.request = .settings
                } label: {
                    Text(l10n.watchdogConfigureRules)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.accent)
                }
                .buttonStyle(.borderless)
            }
        } content: {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                // Rule summary pill row
                HStack(spacing: PharosSpacing.xs + 2) {
                    Image(systemName: config.autoKillEnabled ? "shield.lefthalf.filled" : "bell.badge")
                        .font(.system(size: 11))
                        .foregroundStyle(config.autoKillEnabled ? PharosColor.success : PharosColor.textTertiary)
                    Text(l10n.watchdogGuardRuleSummary(config))
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                        .fill(PharosColor.surfaceSecondary)
                )

                // Top Status Card
                if report.isNominal {
                    nominalStatusBanner
                } else {
                    elevatedStatusBanner(count: report.processes.count)
                }

                // High-load, memory-bloated, or orphan Process Cards
                if !report.processes.isEmpty {
                    VStack(spacing: PharosSpacing.s) {
                        ForEach(report.processes) { process in
                            culpritProcessCard(process, alertMemGB: config.alertMemoryGB)
                        }
                    }
                }

                // Auto-Kill Audit Trail
                if !notifier.autoKillAuditLog.isEmpty {
                    autoKillAuditCard(entries: Array(notifier.autoKillAuditLog.prefix(5)))
                }
            }
        }
    }

    private var nominalStatusBanner: some View {
        HStack(spacing: PharosSpacing.m) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PharosColor.success)

            VStack(alignment: .leading, spacing: 2) {
                Text(l10n.cpuLoadNormal)
                    .font(PharosFont.rowLabel)
                    .foregroundStyle(PharosColor.textPrimary)
                Text(l10n.cpuDiagnosticsDesc)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
            }
            Spacer()
        }
        .padding(PharosSpacing.m)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(PharosColor.success.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .strokeBorder(PharosColor.success.opacity(0.2), lineWidth: 0.5)
        )
    }

    private func elevatedStatusBanner(count: Int) -> some View {
        HStack(spacing: PharosSpacing.m) {
            Image(systemName: "flame.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(PharosColor.warning)

            VStack(alignment: .leading, spacing: 2) {
                Text(l10n.cpuAbnormalProcessCount(count))
                    .font(PharosFont.rowLabel)
                    .foregroundStyle(PharosColor.textPrimary)
                Text(l10n.cpuDiagnosticsDesc)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
            }
            Spacer()
        }
        .padding(PharosSpacing.m)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(PharosColor.warning.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .strokeBorder(PharosColor.warning.opacity(0.2), lineWidth: 0.5)
        )
    }

    private func culpritProcessCard(_ process: CPURunawayProcess, alertMemGB: Int) -> some View {
        let isTerminating = store.terminatingPIDs.contains(process.pid)
        let alertMemBytes = UInt64(alertMemGB) * 1024 * 1024 * 1024
        let isHeavyMemory = process.memoryBytes >= alertMemBytes
            || process.category == .memoryHog
            || process.category == .combinedOverload
        let isCriticalHeat = process.cpuPercent >= 70.0 || process.memoryBytes >= alertMemBytes

        return VStack(alignment: .leading, spacing: PharosSpacing.s) {
            HStack(alignment: .center, spacing: PharosSpacing.s) {
                Image(systemName: leadingIcon(for: process))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(leadingColor(for: process, isCritical: isCriticalHeat))
                    .frame(width: 18)

                Text(process.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(PharosColor.textPrimary)

                Text("PID \(process.pid)")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textTertiary)

                // CPU% Badge
                Text(String(format: "%.0f%% CPU", process.cpuPercent))
                    .font(PharosFont.captionDigits)
                    .fontWeight(.semibold)
                    .foregroundStyle(process.cpuPercent >= 70.0 ? PharosColor.error : (process.cpuPercent >= 35.0 ? PharosColor.warning : PharosColor.textSecondary))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule().fill((process.cpuPercent >= 70.0 ? PharosColor.error : (process.cpuPercent >= 35.0 ? PharosColor.warning : PharosColor.fill)).opacity(process.cpuPercent >= 35.0 ? 0.14 : 1.0))
                    )

                // Memory Footprint Badge (highlighted when heavy)
                if process.memoryBytes > 0 {
                    Text(ByteFormat.short(process.memoryBytes))
                        .font(PharosFont.captionDigits)
                        .fontWeight(isHeavyMemory ? .semibold : .regular)
                        .foregroundStyle(isHeavyMemory ? PharosColor.error : PharosColor.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(
                            Capsule().fill(isHeavyMemory ? PharosColor.error.opacity(0.14) : PharosColor.fill)
                        )
                }

                // Category Badge
                HStack(spacing: 3) {
                    Image(systemName: categoryIcon(for: process.category))
                        .font(.system(size: 8))
                    Text(l10n.cpuCategoryTag(process.category))
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(categoryColor(for: process.category, isCritical: isCriticalHeat))
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(
                    Capsule().fill(categoryColor(for: process.category, isCritical: isCriticalHeat).opacity(0.12))
                )

                // Elapsed Uptime
                if process.elapsedTimeSeconds > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "clock")
                            .font(.system(size: 9))
                        Text(process.formattedElapsedTime)
                    }
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textTertiary)
                }

                Spacer(minLength: 8)

                // Terminate Action Button
                PharosActionButton(
                    isTerminating ? l10n.terminating : l10n.terminateProcess,
                    role: .destructive
                ) {
                    store.terminateCulprit(pid: process.pid)
                }
                .controlSize(.small)
                .disabled(isTerminating || !process.isKillable)
            }

            HStack(alignment: .top, spacing: 4) {
                Image(systemName: "info.circle")
                    .font(.system(size: 10))
                    .foregroundStyle(PharosColor.textTertiary)
                    .padding(.top, 1)

                Text(l10n.cpuCulpritExplanation(process.category))
                    .font(.system(size: 11))
                    .foregroundStyle(PharosColor.textSecondary)
            }

            if !process.fullCommand.isEmpty || (process.workingDirectory != nil && !process.workingDirectory!.isEmpty) {
                VStack(alignment: .leading, spacing: 3) {
                    if !process.fullCommand.isEmpty {
                        HStack(alignment: .top, spacing: 6) {
                            Text(l10n.command + ":")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PharosColor.textTertiary)
                            Text(process.fullCommand)
                                .font(.system(size: 10.5).monospaced())
                                .foregroundStyle(PharosColor.textSecondary)
                                .lineLimit(2)
                                .textSelection(.enabled)
                        }
                    }
                    if let cwd = process.workingDirectory, !cwd.isEmpty {
                        HStack(alignment: .top, spacing: 6) {
                            Text(l10n.workingDir + ":")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(PharosColor.textTertiary)
                            Text(cwd)
                                .font(.system(size: 10.5).monospaced())
                                .foregroundStyle(PharosColor.textTertiary)
                                .lineLimit(1)
                                .textSelection(.enabled)
                        }
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.black.opacity(0.12))
                )
            }
        }
        .padding(PharosSpacing.m)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(PharosColor.surfaceSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .strokeBorder(isCriticalHeat ? PharosColor.error.opacity(0.25) : PharosColor.separator.opacity(0.3), lineWidth: 0.5)
        )
    }

    private func autoKillAuditCard(entries: [AutoKillAuditEntry]) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs + 2) {
            HStack {
                Label(l10n.watchdogRecentAutoKills, systemImage: "shield.checkmark.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(PharosColor.textSecondary)
                Spacer()
                Button(l10n.watchdogClearAuditLog) {
                    notifier.clearAutoKillAuditLog()
                }
                .buttonStyle(.borderless)
                .font(PharosFont.caption)
            }

            ForEach(entries) { entry in
                HStack(spacing: PharosSpacing.s) {
                    Text("\(entry.name) (PID \(entry.pid))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(PharosColor.textPrimary)
                    Text("\(ByteFormat.short(entry.memoryBytes)) · \(Int(entry.cpuPercent.rounded()))% CPU")
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(PharosColor.textSecondary)
                    Spacer()
                    Text(entry.timestamp, style: .relative)
                        .font(.system(size: 10))
                        .foregroundStyle(PharosColor.textTertiary)
                }
            }
        }
        .padding(PharosSpacing.m)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(PharosColor.surfaceSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .strokeBorder(PharosColor.separator.opacity(0.3), lineWidth: 0.5)
        )
    }

    private func leadingIcon(for p: CPURunawayProcess) -> String {
        switch p.category {
        case .memoryHog: return "memorychip.fill"
        case .combinedOverload: return "flame.fill"
        case .runawayOrphan: return "exclamationmark.triangle.fill"
        case .compiler: return "hammer.fill"
        case .highWorkload, .thermalInducement: return "cpu"
        }
    }

    private func leadingColor(for p: CPURunawayProcess, isCritical: Bool) -> Color {
        if p.category == .combinedOverload || p.category == .memoryHog { return PharosColor.error }
        return p.isOrphan ? PharosColor.warning : (isCritical ? PharosColor.error : PharosColor.accent)
    }

    private func categoryIcon(for category: CPUCulpritCategory) -> String {
        switch category {
        case .runawayOrphan: return "link.badge.plus"
        case .compiler: return "hammer.fill"
        case .thermalInducement: return "flame.fill"
        case .highWorkload: return "cpu.fill"
        case .memoryHog: return "memorychip.fill"
        case .combinedOverload: return "bolt.trianglebadge.exclamationmark.fill"
        }
    }

    private func categoryColor(for category: CPUCulpritCategory, isCritical: Bool) -> Color {
        switch category {
        case .memoryHog, .combinedOverload: return PharosColor.error
        case .runawayOrphan: return PharosColor.warning
        case .compiler, .thermalInducement, .highWorkload:
            return isCritical ? PharosColor.error : PharosColor.accent
        }
    }
}
