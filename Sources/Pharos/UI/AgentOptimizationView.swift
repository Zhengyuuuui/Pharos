import AppKit
import SwiftUI
import PharosCore

struct AgentOptimizationView: View {
    let entry: AgentDatabaseEntry
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme

    @State private var selectedLevel: CompactionLevel = .level1StreamEvents
    @State private var autoBackup: Bool = true
    @State private var vacuumAfter: Bool = true
    @State private var showConfirmAlert: Bool = false
    @State private var restoreTargetBackup: AgentBackupSnapshot? = nil
    @State private var showRestoreAlert: Bool = false

    private var profile: AgentDatabaseProfile? {
        store.profiles[entry.id]
    }

    private var isProfiling: Bool {
        store.isProfiling[entry.id] ?? false
    }

    private var isCompacting: Bool {
        store.isCompacting[entry.id] ?? false
    }

    private var exclusivity: (isRunning: Bool, pids: [Int32]) {
        ProcessExclusivityGuard.check(editor: entry.editor)
    }

    var body: some View {
        VStack(spacing: 0) {
            headerBar
            PharosListDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: PharosSpacing.l) {
                    if exclusivity.isRunning {
                        PharosBanner(
                            kind: .error,
                            text: "\(l10n.agentEditorRunningWarning) — \(l10n.agentEditorRunningDesc(entry.editor.displayName, pids: exclusivity.pids))"
                        ) {
                            PharosTag(l10n.agentProcessBlocked, tint: PharosColor.error)
                        }
                    }

                    if let err = store.optimizationErrorMessage {
                        PharosBanner(kind: .error, text: err) {
                            PharosCloseButton(help: l10n.dismiss) {
                                store.optimizationErrorMessage = nil
                            }
                        }
                    }

                    if let result = store.compactionResult {
                        successBanner(result)
                    }

                    if isProfiling && profile == nil {
                        loadingProfileView
                    } else if entry.isEncrypted {
                        encryptedDatabaseView
                    } else if let prof = profile {
                        healthScoreAndMetrics(prof)
                        tableBreakdownSection(prof)
                        compactionOptionsSection(prof)
                        if !store.backupsForOptimizing.isEmpty {
                            backupsSection
                        }
                        if !prof.topHeavySessions.isEmpty {
                            topSessionsSection(prof)
                        }
                    } else {
                        profileFailedView
                    }
                }
                .padding(PharosSpacing.xl)
                .pharosSlimScroller()
            }

            PharosListDivider()
            bottomActionBar
        }
        .frame(minWidth: 700, idealWidth: 760, maxWidth: 840, minHeight: 600, idealHeight: 700, maxHeight: 860)
        .background(PharosColor.windowGradient)
        .alert(l10n.agentStartCompaction, isPresented: $showConfirmAlert) {
            Button(l10n.cancel, role: .cancel) {}
            Button(l10n.agentStartCompaction, role: .destructive) {
                let options = CompactionOptions(
                    level: selectedLevel,
                    autoBackup: autoBackup,
                    vacuumAfter: vacuumAfter
                )
                store.compact(entry: entry, options: options)
            }
        } message: {
            if let prof = profile {
                Text("\(entry.workspaceName)\n\n" + l10n.agentCompactionMessage(level: selectedLevel, reclaimable: ByteFormat.disk(prof.reclaimableBytes)))
            } else {
                Text(entry.workspaceName)
            }
        }
        .alert(l10n.agentRestoreConfirmTitle, isPresented: $showRestoreAlert) {
            Button(l10n.cancel, role: .cancel) { restoreTargetBackup = nil }
            Button(l10n.agentRestoreBackupButton, role: .destructive) {
                if let target = restoreTargetBackup {
                    store.restoreBackup(entry: entry, backupPath: target.backupPath)
                    restoreTargetBackup = nil
                }
            }
        } message: {
            if let target = restoreTargetBackup {
                Text(l10n.agentRestoreConfirmMsg(target.backupPath))
            }
        }
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(spacing: PharosSpacing.m) {
            AgentEditorIconView(editor: entry.editor, customAppPath: entry.customAppPath, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: PharosSpacing.s) {
                    Text(entry.workspaceName)
                        .font(PharosFont.sectionTitle)
                        .lineLimit(1)
                    PharosTag(entry.editor.displayName)
                    AgentScopeBadge(scope: entry.scope)
                }
                HStack(spacing: 6) {
                    Text(entry.filePath)
                        .font(PharosFont.technical)
                        .foregroundStyle(PharosColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    PharosIconButton(systemImage: "folder", help: l10n.revealInFinder, size: 22) {
                        store.revealInFinder(entry)
                    }
                }
            }
            Spacer()
            PharosCloseButton(help: l10n.back, size: 24) {
                dismiss()
            }
        }
        .padding(.horizontal, PharosSpacing.xl)
        .padding(.vertical, PharosSpacing.m + 2)
    }

    private func successBanner(_ res: CompactionResult) -> some View {
        let headline = l10n.agentCompactionSuccess(
            orig: ByteFormat.disk(res.initialSizeBytes),
            final: ByteFormat.disk(res.finalSizeBytes),
            saved: ByteFormat.disk(res.bytesReclaimed)
        )
        let fullText = res.deletedCount > 0
            ? "\(headline)\n\(l10n.agentCompactionPrunedDetail(res.deletedCount, duration: res.duration))"
            : headline
        return PharosBanner(kind: .success, text: fullText)
    }

    // MARK: - Health Score & Capacity Hero Cards

    private func healthScoreAndMetrics(_ prof: AgentDatabaseProfile) -> some View {
        PharosCard {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(l10n.agentHealthScore)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                        HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                            Text("\(prof.healthScore)")
                                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                                .foregroundStyle(healthColor(prof.healthScore))
                            Text("/ 100")
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textTertiary)
                            healthBadge(prof.healthScore)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(l10n.agentReclaimableSpace)
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textSecondary)
                        Text(ByteFormat.disk(prof.reclaimableBytes))
                            .font(.system(size: 24, weight: .semibold).monospacedDigit())
                            .foregroundStyle(prof.reclaimableBytes > 50_000_000 ? PharosColor.amber : PharosColor.success)
                    }
                }

                PharosListDivider()

                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: PharosSpacing.m), count: 4),
                    alignment: .leading,
                    spacing: PharosSpacing.m
                ) {
                    metricItem(
                        title: l10n.agentTotalStorage,
                        value: ByteFormat.disk(prof.totalPhysicalBytes),
                        sub: "\(prof.pageCount) pages",
                        icon: "internaldrive"
                    )
                    metricItem(
                        title: l10n.agentCoreStorage,
                        value: ByteFormat.disk(prof.totalPhysicalBytes > prof.reclaimableBytes ? prof.totalPhysicalBytes - prof.reclaimableBytes : 0),
                        sub: l10n.agentCoreStorage,
                        icon: "bubble.left.and.bubble.right"
                    )
                    metricItem(
                        title: l10n.agentRedundantStorage,
                        value: ByteFormat.disk(prof.reclaimableBytes),
                        sub: "\(Int((Double(prof.reclaimableBytes) / Double(max(1, prof.totalPhysicalBytes)) * 100).rounded()))%",
                        icon: "sparkles",
                        highlight: prof.reclaimableBytes > 100_000_000
                    )
                    metricItem(
                        title: l10n.agentFreelistHoles,
                        value: ByteFormat.disk(prof.freelistBytes),
                        sub: "\(prof.freelistCount) (\(String(format: "%.1f", prof.fragmentationRatio))%)",
                        icon: "circle.grid.cross"
                    )
                }
            }
        }
    }

    private func metricItem(title: String, value: String, sub: String, icon: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10))
                    .foregroundStyle(highlight ? PharosColor.amber : PharosColor.textTertiary)
                Text(title)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
                    .lineLimit(1)
            }
            Text(value)
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .foregroundStyle(highlight ? PharosColor.amber : PharosColor.textPrimary)
                .lineLimit(1)
            Text(sub)
                .font(PharosFont.captionDigits)
                .foregroundStyle(PharosColor.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func healthColor(_ score: Int) -> Color {
        if score >= 80 { return PharosColor.success }
        if score >= 60 { return PharosColor.warning }
        return PharosColor.error
    }

    private func healthBadge(_ score: Int) -> some View {
        let label: String = {
            if score >= 80 { return l10n.agentHealthHealthy }
            if score >= 60 { return l10n.agentHealthModerate }
            if score >= 40 { return l10n.agentHealthBloated }
            return l10n.agentHealthCritical
        }()
        return PharosTag(label, tint: healthColor(score))
    }

    // MARK: - Storage Composition (Non-Tabular Proportional Bars)

    private func tableBreakdownSection(_ prof: AgentDatabaseProfile) -> some View {
        let total = Double(max(1, prof.totalPhysicalBytes))
        let normalBarColor = scheme == .dark ? Color(white: 0.65) : Color(white: 0.35)

        return PharosSection(title: l10n.tableSpaceBreakdown, systemImage: "square.stack.3d.up") {
            VStack(alignment: .leading, spacing: PharosSpacing.s + 2) {
                Text(l10n.agentDeepDiagnosticsDesc)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)

                PharosListDivider()

                VStack(spacing: PharosSpacing.s) {
                    ForEach(prof.tableBreakdown, id: \.name) { tbl in
                        HStack(spacing: PharosSpacing.m) {
                            HStack(spacing: PharosSpacing.xs + 2) {
                                Text(tbl.name)
                                    .font(PharosFont.technical)
                                    .foregroundStyle(PharosColor.textPrimary)
                                    .lineLimit(1)
                                if tbl.isBloatCandidate {
                                    PharosTag(l10n.agentBloatCandidateBadge, systemImage: "flame.fill", tint: PharosColor.error)
                                }
                            }
                            .frame(width: 190, alignment: .leading)

                            GeometryReader { geo in
                                let fraction = min(1.0, Double(tbl.payloadBytes) / total)
                                ZStack(alignment: .leading) {
                                    Capsule(style: .continuous)
                                        .fill(PharosColor.fill)
                                    Capsule(style: .continuous)
                                        .fill(tbl.isBloatCandidate ? PharosColor.error.opacity(0.75) : normalBarColor)
                                        .frame(width: max(4, geo.size.width * fraction))
                                }
                            }
                            .frame(height: 6)

                            Text("\(tbl.rowCount) \(l10n.agentTableRows)")
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textTertiary)
                                .frame(width: 78, alignment: .trailing)

                            Text(ByteFormat.disk(tbl.payloadBytes))
                                .font(PharosFont.captionDigits.weight(.semibold))
                                .foregroundStyle(PharosColor.textPrimary)
                                .frame(width: 68, alignment: .trailing)

                            Text("\(String(format: "%.1f", tbl.percentage))%")
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textTertiary)
                                .frame(width: 44, alignment: .trailing)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Compaction Options & Level Selector

    private func compactionOptionsSection(_ prof: AgentDatabaseProfile) -> some View {
        PharosSection(title: l10n.agentCompactionTitle, systemImage: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                VStack(spacing: PharosSpacing.s) {
                    levelCard(
                        level: .level1StreamEvents,
                        title: l10n.agentCompactionLevel1,
                        desc: l10n.agentCompactionLevel1Desc,
                        isRecommended: true
                    )
                    levelCard(
                        level: .level2Checkpoints,
                        title: l10n.agentCompactionLevel2,
                        desc: l10n.agentCompactionLevel2Desc
                    )
                    levelCard(
                        level: .level3OrphanedAndArchive,
                        title: l10n.agentCompactionLevel3,
                        desc: l10n.agentCompactionLevel3Desc
                    )
                }

                PharosListDivider()

                VStack(alignment: .leading, spacing: PharosSpacing.s) {
                    Toggle(isOn: $autoBackup) {
                        Text(l10n.agentOptionPreflightBackup)
                            .font(PharosFont.caption)
                    }
                    .toggleStyle(.checkbox)

                    Toggle(isOn: $vacuumAfter) {
                        Text(l10n.agentOptionRunVacuum)
                            .font(PharosFont.caption)
                    }
                    .toggleStyle(.checkbox)
                }
            }
        }
    }

    private func levelCard(level: CompactionLevel, title: String, desc: String, isRecommended: Bool = false) -> some View {
        let isSelected = selectedLevel == level
        let shape = RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
        return Button {
            selectedLevel = level
        } label: {
            HStack(alignment: .top, spacing: PharosSpacing.s + 2) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(isSelected ? PharosColor.textPrimary : PharosColor.textTertiary)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: PharosSpacing.s) {
                        Text(title)
                            .font(PharosFont.rowLabel)
                            .foregroundStyle(isSelected ? PharosColor.textPrimary : PharosColor.textSecondary)
                        if isRecommended {
                            PharosTag(l10n.recommendedTag)
                        }
                    }
                    Text(desc)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(PharosSpacing.m)
            .background(shape.fill(isSelected ? PharosColor.fill : PharosColor.surfaceSecondary))
            .overlay(shape.strokeBorder(isSelected ? PharosColor.textPrimary.opacity(0.28) : PharosColor.separator.opacity(0.3), lineWidth: isSelected ? 1 : 0.5))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Backups Section

    private var backupsSection: some View {
        PharosSection(title: l10n.agentBackupsListTitle, systemImage: "clock.arrow.circlepath") {
            Text(l10n.retainLatestRestorePoints)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textTertiary)
        } content: {
            VStack(spacing: 0) {
                ForEach(Array(store.backupsForOptimizing.enumerated()), id: \.element.backupPath) { index, bk in
                    if index > 0 { PharosListDivider() }
                    HStack(spacing: PharosSpacing.m) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 13))
                            .foregroundStyle(PharosColor.textSecondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text((bk.backupPath as NSString).lastPathComponent)
                                .font(PharosFont.technical)
                                .lineLimit(1)
                            Text(Format.relativeAge(bk.createdAt))
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                        Spacer()
                        Text(ByteFormat.disk(bk.fileSizeBytes))
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textSecondary)
                        PharosActionButton(l10n.agentRestoreBackupButton) {
                            restoreTargetBackup = bk
                            showRestoreAlert = true
                        }
                        .controlSize(.small)
                        .disabled(exclusivity.isRunning || isCompacting)
                    }
                    .padding(.vertical, PharosSpacing.s)
                }
            }
        }
    }

    // MARK: - Top Heavy Sessions Section

    private func topSessionsSection(_ prof: AgentDatabaseProfile) -> some View {
        PharosSection(title: l10n.agentTopHeavySessions, systemImage: "bubble.left.and.text.bubble.right") {
            PharosActionButton(l10n.agentExportAllMarkdown, systemImage: "square.and.arrow.up") {
                store.exportAllSessionsMarkdown(entry: entry)
            }
            .controlSize(.small)
        } content: {
            VStack(spacing: 0) {
                ForEach(Array(prof.topHeavySessions.enumerated()), id: \.element.id) { index, s in
                    if index > 0 { PharosListDivider() }
                    HStack(spacing: PharosSpacing.s) {
                        Text(s.title.isEmpty ? s.id : s.title)
                            .font(PharosFont.caption.weight(.medium))
                            .foregroundStyle(PharosColor.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(l10n.agentMessages(s.messageCount))
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textTertiary)
                        Text(ByteFormat.disk(s.sizeBytes))
                            .font(PharosFont.captionDigits.weight(.semibold))
                            .frame(width: 66, alignment: .trailing)
                        PharosActionButton(l10n.agentExportMarkdown) {
                            store.exportSessionMarkdown(entry: entry, sessionId: s.id, defaultTitle: s.title)
                        }
                        .controlSize(.small)
                    }
                    .padding(.vertical, PharosSpacing.s)
                }
            }
        }
    }

    // MARK: - Bottom Action Bar

    private var bottomActionBar: some View {
        HStack(spacing: PharosSpacing.m) {
            PharosActionButton(l10n.back) {
                dismiss()
            }

            Spacer()

            if entry.isEncrypted {
                PharosActionButton(l10n.backupDatabase, systemImage: "arrow.down.doc", role: .primary) {
                    store.backupEntry(entry)
                }
            } else if isCompacting {
                HStack(spacing: PharosSpacing.s) {
                    ProgressView().controlSize(.small)
                    Text(l10n.agentCompacting)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
            } else {
                PharosActionButton(l10n.agentStartCompaction, systemImage: "sparkles", role: .primary) {
                    showConfirmAlert = true
                }
                .disabled(exclusivity.isRunning || isProfiling)
                .help(exclusivity.isRunning ? l10n.agentEditorRunningWarning : "")
            }
        }
        .padding(.horizontal, PharosSpacing.xl)
        .padding(.vertical, PharosSpacing.m)
    }

    // MARK: - Placeholders & Special States

    private var encryptedDatabaseView: some View {
        VStack(spacing: PharosSpacing.l) {
            PharosCard {
                VStack(alignment: .leading, spacing: PharosSpacing.m) {
                    HStack(alignment: .top, spacing: PharosSpacing.m) {
                        Image(systemName: "lock.shield")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(PharosColor.textSecondary)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(l10n.agentDbEncryptedTitle(for: entry.editor))
                                .font(PharosFont.sectionTitle)
                            Text(l10n.agentDbEncryptedDesc(for: entry.editor))
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    PharosListDivider()

                    HStack(spacing: PharosSpacing.l) {
                        metricItem(
                            title: l10n.agentTotalStorage,
                            value: ByteFormat.disk(entry.fileSizeBytes),
                            sub: entry.fileName,
                            icon: "internaldrive"
                        )
                        metricItem(
                            title: l10n.conversationsInDb,
                            value: "\(entry.conversationCount)",
                            sub: l10n.sidecarSynced,
                            icon: "bubble.left.and.bubble.right"
                        )
                        metricItem(
                            title: l10n.cipherAlgorithm,
                            value: "SQLCipher",
                            sub: "AES-256-CBC",
                            icon: "key"
                        )
                    }

                    HStack(spacing: PharosSpacing.s) {
                        PharosActionButton(l10n.backupDatabase, systemImage: "arrow.down.doc", role: .primary) {
                            store.backupEntry(entry)
                        }
                        .controlSize(.small)

                        PharosIconButton(systemImage: "folder", help: l10n.revealInFinder, variant: .filled, size: 26) {
                            store.revealInFinder(entry)
                        }
                    }
                }
            }

            if !entry.conversations.isEmpty {
                PharosSection(title: l10n.loadedConversations, systemImage: "bubble.left.and.text.bubble.right") {
                    VStack(spacing: 0) {
                        ForEach(Array(entry.conversations.prefix(15).enumerated()), id: \.element.id) { index, conv in
                            if index > 0 { PharosListDivider() }
                            HStack(spacing: PharosSpacing.s) {
                                Text(conv.title)
                                    .font(PharosFont.caption.weight(.medium))
                                    .lineLimit(1)
                                Spacer()
                                if let n = conv.messageCount {
                                    Text(l10n.agentMessages(n))
                                        .font(PharosFont.captionDigits)
                                        .foregroundStyle(PharosColor.textTertiary)
                                }
                                if let d = conv.updatedAt ?? conv.createdAt {
                                    Text(Format.relativeAge(d))
                                        .font(PharosFont.caption)
                                        .foregroundStyle(PharosColor.textTertiary)
                                }
                            }
                            .padding(.vertical, PharosSpacing.s)
                        }
                    }
                }
            }
        }
    }

    private var loadingProfileView: some View {
        PharosCard {
            HStack(spacing: PharosSpacing.s) {
                ProgressView().controlSize(.small)
                Text(l10n.loading)
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 180)
        }
    }

    private var profileFailedView: some View {
        PharosCard {
            PharosEmptyState(
                title: l10n.unableToProfileDb,
                systemImage: "exclamationmark.triangle",
                message: l10n.invalidSqliteFileDesc,
                tint: PharosColor.warning
            )
        }
    }
}

// MARK: - Project Relocation Sheet

struct AgentRelocationView: View {
    let entry: AgentDatabaseEntry
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: PharosSpacing.m) {
                Image(systemName: "arrow.triangle.branch")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(PharosColor.fill))
                VStack(alignment: .leading, spacing: 2) {
                    Text(l10n.agentProjectRelocation)
                        .font(PharosFont.sectionTitle)
                    Text(l10n.agentProjectRelocationDesc)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
                Spacer()
                PharosCloseButton(help: l10n.back, size: 24) {
                    dismiss()
                }
            }
            .padding(.horizontal, PharosSpacing.xl)
            .padding(.vertical, PharosSpacing.m + 2)

            PharosListDivider()

            ScrollView {
                VStack(alignment: .leading, spacing: PharosSpacing.m) {
                    if store.missingProjects.isEmpty {
                        PharosCard {
                            PharosEmptyState(
                                title: l10n.agentNoMissingProjects,
                                systemImage: "checkmark.circle",
                                tint: PharosColor.success
                            )
                        }
                    } else {
                        Text(l10n.agentMissingProjectsFound(store.missingProjects.count))
                            .font(PharosFont.rowLabel)
                            .foregroundStyle(PharosColor.error)

                        ForEach(store.missingProjects, id: \.originalDirectory) { proj in
                            missingProjectCard(proj)
                        }
                    }
                }
                .padding(PharosSpacing.xl)
                .pharosSlimScroller()
            }

            PharosListDivider()

            HStack {
                Spacer()
                PharosActionButton(l10n.back) {
                    dismiss()
                }
            }
            .padding(.horizontal, PharosSpacing.xl)
            .padding(.vertical, PharosSpacing.m)
        }
        .frame(minWidth: 620, minHeight: 400)
        .background(PharosColor.windowGradient)
    }

    private func missingProjectCard(_ proj: MissingProjectItem) -> some View {
        PharosCard {
            HStack(spacing: PharosSpacing.m) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(proj.originalDirectory)
                        .font(PharosFont.technical)
                        .foregroundStyle(PharosColor.error)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    HStack(spacing: PharosSpacing.s) {
                        Text(l10n.agentSessions(proj.sessionCount))
                            .font(PharosFont.caption)
                            .foregroundStyle(PharosColor.textTertiary)
                        if let act = proj.lastActiveDate {
                            Text("·").foregroundStyle(PharosColor.textTertiary)
                            Text("\(l10n.agentLastActive): \(Format.relativeAge(act))")
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                    }
                }
                Spacer()
                PharosActionButton(l10n.agentSelectNewProjectFolder, role: .primary) {
                    chooseAndRemap(proj)
                }
                .controlSize(.small)
            }
        }
    }

    private func chooseAndRemap(_ proj: MissingProjectItem) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = l10n.agentRemapButton
        panel.title = l10n.agentSelectNewProjectFolder

        guard panel.runModal() == .OK, let url = panel.url else { return }
        store.remapProject(entry: entry, oldDir: proj.originalDirectory, newDir: url.path)
    }
}
