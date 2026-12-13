import AppKit
import SwiftUI
import UniformTypeIdentifiers
import PharosCore

// MARK: - Editor Detail Page

struct AgentEditorDetailPage: View {
    let editor: AgentEditorKind
    var customName: String? = nil
    var customAppPath: String? = nil

    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var tab: Tab = .databases
    @State private var showMissingPaths = false
    @State private var missingPaths: [AgentKnownPath] = []

    enum Tab: Hashable { case databases, conversations }

    var body: some View {
        let summary = store.summary(for: editor, customName: customName)

        PharosPage {
            topNavigationBar(summary: summary)
        } content: {
            editorHeroCard(summary: summary)

            if let msg = store.statusMessage {
                AgentStatusBanner(message: msg, isSuccess: store.isSuccessMessage) {
                    store.statusMessage = nil
                }
            }

            // Tab Switcher + Contextual Search
            HStack(alignment: .center, spacing: PharosSpacing.m) {
                AgentCapsuleSwitch(
                    selection: $tab,
                    options: [
                        (.databases, "\(l10n.agentTabDatabases) (\(summary?.databaseCount ?? 0))"),
                        (.conversations, "\(l10n.agentTabConversations) (\(summary?.conversationCount ?? 0))")
                    ]
                )

                Spacer(minLength: PharosSpacing.s)

                if tab == .databases {
                    PharosSearchField(text: $store.searchQuery, prompt: l10n.searchDatabasesPlaceholder)
                        .frame(minWidth: 160, maxWidth: 240)
                } else {
                    PharosSearchField(text: $store.detailSearch, prompt: l10n.agentSearchConversations)
                        .frame(minWidth: 180, maxWidth: 280)
                }
            }
            .padding(.horizontal, PharosSpacing.xs)

            switch tab {
            case .databases:
                databasesTab(summary: summary)
            case .conversations:
                conversationsTab
            }
        }
        .task(id: editor) {
            let paths = store.cachedKnownStoragePaths(for: editor)
            let computed = await Task.detached(priority: .utility) {
                paths.filter { !$0.exists }
            }.value
            guard !Task.isCancelled else { return }
            missingPaths = computed
        }
    }

    // MARK: Top Breadcrumb & Actions

    private func topNavigationBar(summary: AgentEditorSummary?) -> some View {
        HStack(alignment: .center, spacing: PharosSpacing.s) {
            Button {
                store.resetSelection()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .semibold))
                    Text(l10n.agentBackToAll)
                        .font(PharosFont.caption.weight(.medium))
                }
                .foregroundStyle(PharosColor.textPrimary)
                .padding(.horizontal, PharosSpacing.m - 2)
                .padding(.vertical, PharosSpacing.xs + 2)
                .pharosSurfaceCard(cornerRadius: PharosRadius.control)
                .contentShape(RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous))
            }
            .buttonStyle(.plain)
            .keyboardShortcut("[", modifiers: .command)

            Spacer()

            HStack(spacing: PharosSpacing.s) {
                if editor == .custom {
                    PharosConfirmButton(
                        title: l10n.agentRemoveCustomApp,
                        systemImage: "trash",
                        confirmTitle: l10n.delete
                    ) {
                        store.removeCustomApplication(named: customName, appPath: customAppPath)
                    }
                    .help(l10n.agentRemoveCustomAppHelp)
                }

                if let s = summary, s.orphanedCount > 0 {
                    PharosConfirmButton(
                        title: l10n.cleanEditorOrphaned,
                        systemImage: "trash",
                        confirmTitle: l10n.cleanEditorOrphanedConfirm
                    ) {
                        store.cleanOrphaned(for: editor)
                    }
                    .help(l10n.cleanEditorOrphanedHelp)
                }

                PharosIconButton(
                    systemImage: "arrow.clockwise",
                    help: l10n.refreshNow,
                    variant: .filled,
                    size: 28
                ) {
                    store.scan()
                }
                .disabled(store.isScanning)
                .contextMenu {
                    Button {
                        store.scan(forceFull: true)
                    } label: {
                        Label(l10n.agentForceFullScan, systemImage: "arrow.triangle.2.circlepath")
                    }
                }
            }
        }
    }

    // MARK: Compact Editorial Identity Header

    private func editorHeroCard(summary: AgentEditorSummary?) -> some View {
        let title = customName ?? editor.displayName
        let isInstalled = store.isInstalled(editor, customAppPath: customAppPath)
        let shape = RoundedRectangle(cornerRadius: PharosRadius.container, style: .continuous)

        return VStack(alignment: .leading, spacing: PharosSpacing.m) {
            HStack(alignment: .center, spacing: PharosSpacing.l) {
                AgentEditorIconView(editor: editor, customAppPath: customAppPath, size: 44)

                VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                    HStack(spacing: PharosSpacing.s) {
                        Text(title)
                            .font(PharosFont.pageTitle)
                            .foregroundStyle(PharosColor.textPrimary)
                            .lineLimit(1)

                        HStack(spacing: 4) {
                            Circle()
                                .fill(isInstalled ? PharosColor.success : PharosColor.textTertiary.opacity(0.5))
                                .frame(width: 6, height: 6)
                            Text(isInstalled ? l10n.appInstalled : l10n.appNotInstalled)
                                .font(PharosFont.caption)
                                .foregroundStyle(isInstalled ? PharosColor.textSecondary : PharosColor.textTertiary)
                        }
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, 2)
                        .background(Capsule(style: .continuous).fill(PharosColor.fill.opacity(0.75)))

                        if let orphaned = summary?.orphanedCount, orphaned > 0 {
                            PharosTag(
                                "\(orphaned) \(l10n.orphanedWorkspaces)",
                                systemImage: "exclamationmark.triangle.fill",
                                tint: PharosColor.error
                            )
                        }
                    }

                    HStack(spacing: PharosSpacing.s) {
                        Text(l10n.agentHudDbsAndSessions(summary?.databaseCount ?? 0, summary?.conversationCount ?? 0))
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textSecondary)

                        if let last = summary?.lastModified {
                            Text("·").foregroundStyle(PharosColor.textTertiary)
                            Text("\(l10n.agentLastActive) \(Format.relativeAge(last))")
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                    }
                }

                Spacer(minLength: PharosSpacing.m)

                VStack(alignment: .trailing, spacing: PharosSpacing.xxs) {
                    Text(ByteFormat.disk(summary?.totalBytes ?? 0))
                        .font(PharosFont.metricValue)
                        .foregroundStyle(PharosColor.textPrimary)
                        .contentTransition(.numericText())
                    Text(l10n.totalStorageSize)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                }
            }

            if let s = summary, s.totalBytes > 0 {
                VStack(alignment: .leading, spacing: PharosSpacing.xs + 2) {
                    AgentScopeStoneRibbon(
                        workspaceBytes: s.workspaceBytes,
                        globalBytes: s.globalBytes,
                        cacheBytes: s.cacheBytes,
                        height: 5.5
                    )

                    HStack(spacing: PharosSpacing.m) {
                        if s.workspaceBytes > 0 { heroScopeStat(l10n.scopeWorkspace, bytes: s.workspaceBytes) }
                        if s.globalBytes > 0 { heroScopeStat(l10n.scopeGlobal, bytes: s.globalBytes) }
                        if s.cacheBytes > 0 { heroScopeStat(l10n.scopeVectorCache, bytes: s.cacheBytes) }
                        Spacer()
                    }
                }
            }
        }
        .padding(.horizontal, PharosSpacing.xl)
        .padding(.vertical, PharosSpacing.l)
        .background {
            shape.fill(PharosColor.surfaceSecondary)
                .overlay {
                    shape.fill(
                        EllipticalGradient(
                            colors: [PharosColor.favoritePreviewGlow, .clear],
                            center: UnitPoint(x: 0.88, y: 0.35),
                            endRadiusFraction: 0.68
                        )
                    )
                }
                .overlay {
                    shape.strokeBorder(PharosColor.separator.opacity(0.32), lineWidth: 0.5)
                }
        }
    }

    private func heroScopeStat(_ label: String, bytes: UInt64) -> some View {
        HStack(spacing: PharosSpacing.xs) {
            Text(label)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textTertiary)
            Text(ByteFormat.disk(bytes))
                .font(PharosFont.captionDigits.weight(.medium))
                .foregroundStyle(PharosColor.textSecondary)
        }
    }

    // MARK: Databases Tab

    private func databasesTab(summary: AgentEditorSummary?) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.l) {
            AgentDatabaseFilterBar(
                scope: $store.selectedScope,
                onlyOrphaned: $store.showOnlyOrphaned,
                sortOrder: $store.sortOrder,
                hasOrphaned: (summary?.orphanedCount ?? 0) > 0
            )
            .padding(.horizontal, PharosSpacing.xs)

            if store.filteredEntries.isEmpty {
                PharosCard {
                    PharosEmptyState(
                        title: store.searchQuery.isEmpty && store.selectedScope == nil && !store.showOnlyOrphaned
                            ? l10n.noAgentDbsFound
                            : l10n.agentDbNoMatch,
                        systemImage: "cylinder.split.1x2"
                    )
                }
            } else {
                AgentDatabaseDeck(
                    entries: store.filteredEntries,
                    showsEditor: false,
                    query: store.searchQuery
                )
            }

            if !missingPaths.isEmpty {
                missingPathsShelf(missingPaths)
            }
        }
    }

    private func missingPathsShelf(_ missing: [AgentKnownPath]) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.s) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showMissingPaths.toggle()
                }
            } label: {
                HStack(spacing: PharosSpacing.xs + 2) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(showMissingPaths ? 90 : 0))
                    Text(l10n.agentPathsNotCreated(missing.count))
                        .font(PharosFont.caption)
                }
                .foregroundStyle(PharosColor.textTertiary)
                .padding(.horizontal, PharosSpacing.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showMissingPaths {
                PharosCard(padding: PharosSpacing.m) {
                    VStack(alignment: .leading, spacing: PharosSpacing.s) {
                        ForEach(Array(missing.enumerated()), id: \.element.id) { index, path in
                            if index > 0 { PharosListDivider() }
                            HStack(spacing: PharosSpacing.s) {
                                AgentScopeBadge(scope: path.scope)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(path.label)
                                        .font(PharosFont.caption.weight(.medium))
                                        .foregroundStyle(PharosColor.textSecondary)
                                    Text(path.fullPath)
                                        .font(PharosFont.technical)
                                        .foregroundStyle(PharosColor.textTertiary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                        .textSelection(.enabled)
                                }
                                Spacer()
                            }
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.top, PharosSpacing.xs)
    }

    // MARK: Conversations Tab (Chronological Editorial Journal)

    private var conversationsTab: some View {
        let refs = store.conversationRefs(for: editor, customName: customName)
        return VStack(alignment: .leading, spacing: PharosSpacing.m) {
            if store.isTruncated(editor) {
                HStack(spacing: PharosSpacing.xs + 2) {
                    Image(systemName: "info.circle")
                        .font(.system(size: 11))
                    Text(l10n.agentTruncatedNote)
                        .font(PharosFont.caption)
                }
                .foregroundStyle(PharosColor.textTertiary)
                .padding(.horizontal, PharosSpacing.xs)
            }

            if refs.isEmpty {
                PharosCard {
                    PharosEmptyState(
                        title: store.detailSearch.isEmpty ? l10n.noConversationsForEditor : l10n.agentConvNoMatch,
                        systemImage: "bubble.left.and.text.bubble.right"
                    )
                }
            } else {
                AgentConversationDeck(rows: refs.map { .init(ref: $0, showsDatabase: true) })
            }
        }
    }
}

// MARK: - Unified Interlocking Proportional Database Bento (Zero Separated Tiers)

struct AgentDatabaseDeck: View {
    let entries: [AgentDatabaseEntry]
    let showsEditor: Bool
    let query: String

    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var inspectedEntryID: String? = nil
    @State private var displayLimit = 18
    @State private var containerWidth: CGFloat = 700

    private static let interlockMinWidth: CGFloat = 600
    private static let heroHeight: CGFloat = 228
    private static let companionHeight: CGFloat = 108 // 108 + 12 + 108 == 228 exact lock

    var body: some View {
        let visible = Array(entries.prefix(displayLimit))
        let rows = AgentBentoLayout.plan(visible, weightOf: \.fileSizeBytes)
        let totalBytes = max(UInt64(1), entries.reduce(UInt64(0)) { $0 + $1.fileSizeBytes })
        let maxBytes = max(UInt64(1), entries.map(\.fileSizeBytes).max() ?? 1)
        let isWide = containerWidth >= Self.interlockMinWidth

        VStack(alignment: .leading, spacing: PharosSpacing.m) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                let rowItems = items(in: row)
                VStack(alignment: .leading, spacing: PharosSpacing.s) {
                    rowView(row, isWide: isWide, totalBytes: totalBytes, maxBytes: maxBytes)

                    if let inspected = rowItems.first(where: { $0.id == inspectedEntryID }) {
                        AgentDatabaseDrawer(
                            entry: inspected,
                            query: query,
                            onClose: { toggleInspect(inspected.id) }
                        )
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }

            if entries.count > displayLimit {
                let remaining = entries.count - displayLimit
                HStack(spacing: PharosSpacing.m) {
                    Text(l10n.showingCount(shown: displayLimit, total: entries.count))
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                    PharosActionButton(l10n.agentExpandRemainingWorkspaces(min(remaining, 36))) {
                        displayLimit += 36
                    }
                    .controlSize(.small)
                    if remaining > 36 {
                        PharosActionButton(l10n.showAll) {
                            displayLimit = entries.count
                        }
                        .controlSize(.small)
                    }
                }
                .padding(.top, PharosSpacing.xs)
                .frame(maxWidth: .infinity)
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: AgentDetailBentoWidthKey.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(AgentDetailBentoWidthKey.self) { width in
            if abs(width - containerWidth) > 2 {
                containerWidth = width
            }
        }
        .onChange(of: entries.map(\.id)) { _, ids in
            if let inspected = inspectedEntryID, !ids.contains(inspected) {
                inspectedEntryID = nil
            }
        }
    }

    @ViewBuilder
    private func rowView(
        _ row: AgentBentoLayout.Row<AgentDatabaseEntry>,
        isWide: Bool,
        totalBytes: UInt64,
        maxBytes: UInt64
    ) -> some View {
        switch row {
        case .soloHero(let entry):
            dbCard(entry, tier: .hero, totalBytes: totalBytes, maxBytes: maxBytes)
                .frame(minHeight: 204)

        case .weightedPair(let left, let right, let leftFrac):
            if isWide {
                ProportionalHStackLayout(weights: [leftFrac, 1 - leftFrac], spacing: PharosSpacing.m) {
                    dbCard(left, tier: .hero, totalBytes: totalBytes, maxBytes: maxBytes)
                    dbCard(right, tier: .companionTop, totalBytes: totalBytes, maxBytes: maxBytes)
                }
                .frame(height: Self.heroHeight)
            } else {
                VStack(spacing: PharosSpacing.m) {
                    dbCard(left, tier: .hero, totalBytes: totalBytes, maxBytes: maxBytes)
                    dbCard(right, tier: .companionTop, totalBytes: totalBytes, maxBytes: maxBytes)
                }
            }

        case .interlockingHero(let lead, let topRight, let bottomRight, let leadFrac):
            if isWide {
                ProportionalHStackLayout(weights: [leadFrac, 1 - leadFrac], spacing: PharosSpacing.m) {
                    dbCard(lead, tier: .hero, totalBytes: totalBytes, maxBytes: maxBytes)
                        .frame(height: Self.heroHeight)

                    VStack(spacing: PharosSpacing.m) {
                        dbCard(topRight, tier: .companionTop, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(height: Self.companionHeight)
                        dbCard(bottomRight, tier: .companionBottom, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(height: Self.companionHeight)
                    }
                }
                .frame(height: Self.heroHeight)
            } else {
                VStack(spacing: PharosSpacing.m) {
                    dbCard(lead, tier: .hero, totalBytes: totalBytes, maxBytes: maxBytes)
                    HStack(spacing: PharosSpacing.m) {
                        dbCard(topRight, tier: .companionTop, totalBytes: totalBytes, maxBytes: maxBytes)
                        dbCard(bottomRight, tier: .companionBottom, totalBytes: totalBytes, maxBytes: maxBytes)
                    }
                }
            }

        case .weightedRow(let weighted):
            if isWide || weighted.count <= 2 {
                ProportionalHStackLayout(weights: weighted.map(\.weightFraction), spacing: PharosSpacing.m) {
                    ForEach(weighted) { w in
                        dbCard(w.item, tier: .medium, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(height: 94)
                    }
                }
                .frame(height: 94)
            } else {
                VStack(spacing: PharosSpacing.m) {
                    ForEach(weighted) { w in
                        dbCard(w.item, tier: .medium, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(height: 86)
                    }
                }
            }

        case .compactRow(let items):
            if isWide {
                HStack(spacing: PharosSpacing.m) {
                    ForEach(items) { entry in
                        dbCard(entry, tier: .compact, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(maxWidth: .infinity)
                            .frame(height: 74)
                    }
                }
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: PharosSpacing.m), GridItem(.flexible(), spacing: PharosSpacing.m)],
                    spacing: PharosSpacing.m
                ) {
                    ForEach(items) { entry in
                        dbCard(entry, tier: .compact, totalBytes: totalBytes, maxBytes: maxBytes)
                            .frame(height: 74)
                    }
                }
            }
        }
    }

    private func dbCard(
        _ entry: AgentDatabaseEntry,
        tier: AgentDatabaseBentoCard.Tier,
        totalBytes: UInt64,
        maxBytes: UInt64
    ) -> some View {
        AgentDatabaseBentoCard(
            entry: entry,
            tier: tier,
            totalGroupBytes: totalBytes,
            maxGroupBytes: maxBytes,
            showsEditor: showsEditor,
            isSelected: inspectedEntryID == entry.id
        ) {
            toggleInspect(entry.id)
        }
    }

    private func items(in row: AgentBentoLayout.Row<AgentDatabaseEntry>) -> [AgentDatabaseEntry] {
        switch row {
        case .soloHero(let a): return [a]
        case .weightedPair(let a, let b, _): return [a, b]
        case .interlockingHero(let a, let b, let c, _): return [a, b, c]
        case .weightedRow(let list): return list.map(\.item)
        case .compactRow(let list): return list
        }
    }

    private func toggleInspect(_ id: String) {
        let next = (inspectedEntryID == id) ? nil : id
        if reduceMotion {
            inspectedEntryID = next
        } else {
            withAnimation(.spring(duration: 0.24, bounce: 0.0)) {
                inspectedEntryID = next
            }
        }
    }
}

private struct AgentDetailBentoWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 700
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Clean Size-Depth Database Bento Card (Minimal Typography, Zero Icon Noise)

private struct AgentDatabaseBentoCard: View {
    enum Tier { case hero, companionTop, companionBottom, medium, compact }

    let entry: AgentDatabaseEntry
    let tier: Tier
    let totalGroupBytes: UInt64
    let maxGroupBytes: UInt64
    let showsEditor: Bool
    let isSelected: Bool
    let onSelect: () -> Void

    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false

    private static let homePath = FileManager.default.homeDirectoryForCurrentUser.path

    private var shortenedPath: String {
        let raw = entry.workspacePath ?? entry.filePath
        if raw.hasPrefix(Self.homePath) {
            return "~" + raw.dropFirst(Self.homePath.count)
        }
        return raw
    }

    private var sharePercent: Int {
        guard totalGroupBytes > 0 else { return 0 }
        return Int((Double(entry.fileSizeBytes) / Double(totalGroupBytes) * 100).rounded())
    }

    private var isSlimmable: Bool {
        !entry.isEncrypted && (entry.fileSizeBytes > 50_000_000 || entry.editor == .openCode || entry.editor == .cursor)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
        let tone = AgentBentoSurfaceTone.resolve(
            bytes: entry.fileSizeBytes,
            maxBytes: maxGroupBytes,
            scheme: scheme,
            isOrphaned: entry.isOrphaned,
            isEncrypted: entry.isEncrypted
        )

        Group {
            switch tier {
            case .hero: heroBody(tone)
            case .companionTop, .companionBottom: companionBody(tone)
            case .medium: mediumBody(tone)
            case .compact: compactBody(tone)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(shape.fill(tone.background))
        .overlay {
            shape.strokeBorder(
                tone.borderColor(hovering: hovering, isSelected: isSelected, contrast: contrast, scheme: scheme),
                lineWidth: isSelected ? 1.15 : 0.5
            )
        }
        .background(
            shape
                .fill(scheme == .dark ? Color.clear : Color.black.opacity(tone.isObsidianLightMode ? 0.09 : 0.032))
                .offset(y: tone.isObsidianLightMode ? 2 : 1.5)
        )
        .contentShape(shape)
        .onTapGesture(perform: onSelect)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.14), value: hovering)
        .help("\(entry.workspaceName) · \(ByteFormat.disk(entry.fileSizeBytes)) · \(shortenedPath)")
        .contextMenu {
            AgentArchiveMenuItems(entry: entry)
        }
    }

    private func heroBody(_ tone: AgentBentoSurfaceTone) -> some View {
        let previewSessions = Array(entry.conversations.prefix(2))

        return VStack(alignment: .leading, spacing: PharosSpacing.s + 2) {
            HStack(alignment: .top, spacing: PharosSpacing.s) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        if showsEditor {
                            AgentEditorIconView(editor: entry.editor, customAppPath: entry.customAppPath, size: 18, isOrphaned: entry.isOrphaned)
                        }
                        Text(entry.workspaceName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(tone.primaryText)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    HStack(spacing: 6) {
                        Text(scopeLabel)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(tone.secondaryText)
                        if entry.isOrphaned {
                            Text("· \(l10n.orphanedWorkspaces)")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(PharosColor.error)
                        } else if entry.isEncrypted {
                            Text("· \(l10n.agentDbEncryptedBadge(for: entry.editor))")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(tone.secondaryText)
                        } else if isSlimmable {
                            Text("· \(l10n.agentLosslessBadge)")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(PharosColor.amber)
                        }
                    }
                }

                Spacer(minLength: PharosSpacing.xs)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(ByteFormat.disk(entry.fileSizeBytes))
                        .font(.system(size: 25, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tone.primaryText)
                        .fixedSize()
                    Text(sharePercent > 0 ? "\(sharePercent)% · \(Format.relativeAge(entry.lastModified))" : Format.relativeAge(entry.lastModified))
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(tone.tertiaryText)
                        .fixedSize()
                }
            }

            if !previewSessions.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(previewSessions) { conv in
                        HStack(spacing: 8) {
                            Text(conv.title)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(tone.primaryText.opacity(0.9))
                                .lineLimit(1)
                            Spacer(minLength: 4)
                            if let n = conv.messageCount {
                                Text(l10n.agentMessages(n))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(tone.tertiaryText)
                                    .fixedSize()
                            }
                        }
                    }
                }
                .padding(.horizontal, PharosSpacing.m)
                .padding(.vertical, PharosSpacing.s)
                .background(
                    RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                        .fill(tone.insetFill)
                )
            } else {
                Text(shortenedPath)
                    .font(PharosFont.technical)
                    .foregroundStyle(tone.secondaryText)
                    .lineLimit(2)
                    .truncationMode(.head)
            }

            Spacer(minLength: 0)

            HStack(spacing: PharosSpacing.s) {
                if isSlimmable {
                    Button {
                        store.optimizingEntry = entry
                    } label: {
                        Text(l10n.agentDeepDiagnostics)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(tone.primaryButtonText)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5.5)
                            .background(Capsule(style: .continuous).fill(tone.primaryButtonFill))
                    }
                    .buttonStyle(.plain)
                }

                Button(action: onSelect) {
                    Text(isSelected ? l10n.agentHideSessions : l10n.agentInspectSessions)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(isSelected ? tone.primaryButtonText : tone.primaryText)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 5.5)
                        .background(
                            Capsule(style: .continuous).fill(
                                isSelected ? tone.primaryButtonFill : tone.secondaryButtonFill
                            )
                        )
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                Menu {
                    AgentArchiveMenuItems(entry: entry)
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tone.secondaryText)
                        .frame(width: 24, height: 24)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help(l10n.moreActions)
            }
        }
        .padding(PharosSpacing.l)
    }

    private func companionBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            HStack(spacing: 6) {
                if showsEditor {
                    AgentEditorIconView(editor: entry.editor, customAppPath: entry.customAppPath, size: 16, isOrphaned: entry.isOrphaned)
                }
                Text(entry.workspaceName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if sharePercent > 0 {
                    Text("\(sharePercent)%")
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(tone.tertiaryText)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                Text(ByteFormat.disk(entry.fileSizeBytes))
                    .font(.system(size: 19, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(subtitleMeta)
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(entry.isOrphaned ? PharosColor.error : tone.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, PharosSpacing.m + 3)
        .padding(.vertical, PharosSpacing.m)
    }

    private func mediumBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            HStack(spacing: 6) {
                if showsEditor {
                    AgentEditorIconView(editor: entry.editor, customAppPath: entry.customAppPath, size: 16, isOrphaned: entry.isOrphaned)
                }
                Text(entry.workspaceName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 4)
                if entry.isOrphaned {
                    Text(l10n.orphanedWorkspaces)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(PharosColor.error)
                } else if entry.isEncrypted {
                    Text(l10n.agentDbEncryptedBadge(for: entry.editor))
                        .font(.system(size: 10))
                        .foregroundStyle(tone.tertiaryText)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(ByteFormat.disk(entry.fileSizeBytes))
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(entry.conversationCount > 0 ? l10n.agentSessions(entry.conversationCount) : Format.relativeAge(entry.lastModified))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(tone.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, PharosSpacing.m + 2)
        .padding(.vertical, PharosSpacing.m)
    }

    private func compactBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            HStack(spacing: 5) {
                if showsEditor {
                    AgentEditorIconView(editor: entry.editor, customAppPath: entry.customAppPath, size: 15, isOrphaned: entry.isOrphaned)
                }
                Text(entry.workspaceName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 2)
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(ByteFormat.disk(entry.fileSizeBytes))
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(entry.conversationCount > 0 ? "\(entry.conversationCount)" : scopeLabel)
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(entry.isOrphaned ? PharosColor.error : tone.tertiaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, PharosSpacing.m)
        .padding(.vertical, PharosSpacing.s + 2)
    }

    private var subtitleMeta: String {
        if entry.isOrphaned { return l10n.orphanedWorkspaces }
        if entry.conversationCount > 0 { return l10n.agentSessions(entry.conversationCount) }
        return scopeLabel
    }

    private var scopeLabel: String {
        switch entry.scope {
        case .global: return l10n.agentScopeShortGlobal
        case .workspace: return l10n.agentScopeShortWorkspace
        case .vectorCache: return l10n.agentScopeShortCache
        }
    }
}

// MARK: - Shared Lazy Archive Context Menu (Evaluates Delete Policy Lazily on Open)

private struct AgentArchiveMenuItems: View {
    let entry: AgentDatabaseEntry
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let verdict = store.deleteVerdict(entry)
        let deletable: Bool = { if case .allowed = verdict { return true } else { return false } }()

        Button {
            store.optimizingEntry = entry
        } label: {
            Label(l10n.agentDeepDiagnostics, systemImage: "sparkles")
        }

        Button {
            store.relocatingEntry = entry
        } label: {
            Label(l10n.agentProjectRelocation, systemImage: "arrow.triangle.branch")
        }

        if entry.conversationCount > 0 {
            Button {
                store.exportAllSessionsMarkdown(entry: entry)
            } label: {
                Label(l10n.agentExportAllMarkdown, systemImage: "doc.text")
            }
        }

        Divider()

        if entry.workspacePath != nil && !entry.isOrphaned {
            Button {
                store.openProjectInTerminal(entry)
            } label: {
                Label(l10n.openInTerminal, systemImage: "terminal")
            }
        }

        Button {
            store.revealInFinder(entry)
        } label: {
            Label(l10n.revealInFinder, systemImage: "folder")
        }

        Button {
            store.backupEntry(entry)
        } label: {
            Label(l10n.backupDatabase, systemImage: "arrow.down.doc")
        }

        Divider()

        if deletable {
            Button(role: .destructive) {
                store.confirmAndDelete(entry)
            } label: {
                Label(l10n.delete, systemImage: "trash")
            }
        } else {
            Button {} label: {
                Label(l10n.agentDeleteDisabledHelp(verdict), systemImage: "lock")
            }
            .disabled(true)
        }
    }
}

// MARK: - Full-Width Unfolding Session Drawer

private struct AgentDatabaseDrawer: View {
    let entry: AgentDatabaseEntry
    let query: String
    let onClose: () -> Void

    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let hits = entry.conversations.filter { AgentChatCatalog.matches($0, query: query) }
        let convs = hits.isEmpty ? entry.conversations : hits
        let verdict = store.deleteVerdict(entry)
        let deletable: Bool = { if case .allowed = verdict { return true } else { return false } }()

        VStack(alignment: .leading, spacing: PharosSpacing.m) {
            // Drawer Header: Identity + Quick Actions
            HStack(alignment: .center, spacing: PharosSpacing.s) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: PharosSpacing.s) {
                        Text(entry.workspaceName)
                            .font(PharosFont.rowLabel.weight(.semibold))
                            .foregroundStyle(PharosColor.textPrimary)
                        AgentScopeBadge(scope: entry.scope)
                        PharosTag(ByteFormat.disk(entry.fileSizeBytes), monospaced: true)
                    }
                    Text(entry.filePath)
                        .font(PharosFont.technical)
                        .foregroundStyle(PharosColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }

                Spacer(minLength: PharosSpacing.s)

                HStack(spacing: PharosSpacing.xs + 2) {
                    PharosActionButton(l10n.agentDeepDiagnostics, systemImage: "sparkles") {
                        store.optimizingEntry = entry
                    }
                    .controlSize(.small)

                    if entry.workspacePath != nil && !entry.isOrphaned {
                        PharosIconButton(systemImage: "terminal", help: l10n.openInTerminal, variant: .filled, size: 24) {
                            store.openProjectInTerminal(entry)
                        }
                    }

                    PharosIconButton(systemImage: "folder", help: l10n.revealInFinder, variant: .filled, size: 24) {
                        store.revealInFinder(entry)
                    }

                    PharosIconButton(systemImage: "arrow.down.doc", help: l10n.backupDatabase, variant: .filled, size: 24) {
                        store.backupEntry(entry)
                    }

                    if deletable {
                        PharosActionButton(l10n.delete, systemImage: "trash", role: .destructive) {
                            store.confirmAndDelete(entry)
                        }
                        .controlSize(.small)
                    }

                    PharosCloseButton(help: l10n.agentHideSessions, size: 22, action: onClose)
                }
            }

            PharosListDivider()

            if convs.isEmpty {
                HStack(spacing: PharosSpacing.s) {
                    Image(systemName: "bubble.left.and.text.bubble.right")
                        .font(.system(size: 13))
                        .foregroundStyle(PharosColor.textTertiary)
                    Text(l10n.noConversationsParsed)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
                .padding(.vertical, PharosSpacing.s)
            } else {
                AgentConversationDeck(
                    rows: convs.map {
                        .init(
                            ref: AgentConversationRef(
                                conversation: $0,
                                entryId: entry.id,
                                databaseName: entry.workspaceName,
                                databasePath: entry.filePath,
                                scope: entry.scope
                            ),
                            showsDatabase: false
                        )
                    }
                )

                if entry.conversations.count >= AgentChatCatalog.readerConversationCap {
                    Label(l10n.agentTruncatedNote, systemImage: "info.circle")
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                }
            }
        }
        .padding(PharosSpacing.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .fill(PharosColor.surfaceSecondary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
                .strokeBorder(PharosColor.separator.opacity(0.45), lineWidth: 0.5)
        )
    }
}

// MARK: - Editorial Chronological Timeline Conversation Feed (Non-Tabular Journal)

struct AgentConversationDeck: View {
    struct Row: Identifiable {
        let ref: AgentConversationRef
        let showsDatabase: Bool
        var id: String { ref.id }
    }

    let rows: [Row]
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var limit = 30
    @State private var expanded: Set<String> = []

    var body: some View {
        let visible = Array(rows.prefix(limit))
        let showsDBLookup = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0.showsDatabase) })
        let sections = AgentConversationTimeline.group(visible.map(\.ref))

        VStack(alignment: .leading, spacing: PharosSpacing.l) {
            ForEach(sections) { section in
                VStack(alignment: .leading, spacing: PharosSpacing.s) {
                    // Chronological editorial divider header
                    HStack(spacing: PharosSpacing.s) {
                        Text(l10n.agentTimelineBucket(section.bucket))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(PharosColor.textSecondary)
                        Text("\(section.items.count)")
                            .font(.system(size: 10, weight: .medium).monospacedDigit())
                            .foregroundStyle(PharosColor.textTertiary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Capsule(style: .continuous).fill(PharosColor.fill))
                        Rectangle()
                            .fill(PharosColor.separator.opacity(0.35))
                            .frame(height: 0.5)
                    }
                    .padding(.horizontal, PharosSpacing.xs)

                    // Left-rail timeline entries (airy journal notes, zero spreadsheet boxes)
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(section.items.enumerated()), id: \.element.id) { index, ref in
                            AgentTimelineEntryView(
                                ref: ref,
                                showsDatabase: showsDBLookup[ref.id] ?? false,
                                isLastInBucket: index == section.items.count - 1,
                                isExpanded: expanded.contains(ref.id)
                            ) {
                                let toggle = {
                                    if expanded.contains(ref.id) {
                                        expanded.remove(ref.id)
                                    } else {
                                        expanded.insert(ref.id)
                                    }
                                }
                                if reduceMotion {
                                    toggle()
                                } else {
                                    withAnimation(.easeInOut(duration: 0.16)) { toggle() }
                                }
                            }
                        }
                    }
                }
            }

            if rows.count > limit {
                HStack(spacing: PharosSpacing.m) {
                    Text(l10n.showingCount(shown: limit, total: rows.count))
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                    PharosActionButton(l10n.loadMore) { limit += 60 }
                        .controlSize(.small)
                    PharosActionButton(l10n.showAll) { limit = rows.count }
                        .controlSize(.small)
                }
                .padding(.top, PharosSpacing.xs)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct AgentTimelineEntryView: View {
    let ref: AgentConversationRef
    let showsDatabase: Bool
    let isLastInBucket: Bool
    let isExpanded: Bool
    let onToggle: () -> Void

    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var hovering = false

    private var c: AgentConversationSummary { ref.conversation }

    private var parentEntry: AgentDatabaseEntry? {
        store.entries.first { $0.id == ref.entryId }
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)

        HStack(alignment: .top, spacing: PharosSpacing.m) {
            // Minimal stone timeline rail
            VStack(spacing: 0) {
                Circle()
                    .fill(isExpanded || hovering ? PharosColor.textPrimary : PharosColor.textTertiary.opacity(0.6))
                    .frame(width: 6, height: 6)
                    .padding(.top, 11)
                if !isLastInBucket {
                    Rectangle()
                        .fill(PharosColor.separator.opacity(0.4))
                        .frame(width: 1)
                        .frame(maxHeight: .infinity)
                        .padding(.top, 4)
                }
            }
            .frame(width: 10)

            // Airy editorial journal note
            VStack(alignment: .leading, spacing: PharosSpacing.xs + 1) {
                HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                    Text(c.title)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(PharosColor.textPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: PharosSpacing.s)

                    HStack(spacing: PharosSpacing.xs + 2) {
                        if let mode = c.mode {
                            AgentModeBadge(mode: mode)
                        }
                        if let d = ref.sortDate {
                            Text(Format.relativeAge(d))
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textTertiary)
                        }
                        PharosMoreMenu(help: l10n.moreActions) {
                            conversationMenu()
                        }
                    }
                    .fixedSize()
                }

                if let snippet = c.snippet, !snippet.isEmpty {
                    Text(snippet)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: PharosSpacing.s) {
                    if showsDatabase {
                        HStack(spacing: 3.5) {
                            Image(systemName: "folder")
                                .font(.system(size: 9))
                            Text(ref.databaseName)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(PharosColor.textSecondary)
                    }

                    if let n = c.messageCount {
                        if showsDatabase {
                            Text("·").foregroundStyle(PharosColor.textTertiary)
                        }
                        Text(l10n.agentMessages(n))
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textTertiary)
                    }

                    Spacer()
                }

                if isExpanded {
                    VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                        if let d = c.createdAt {
                            metaRow(l10n.agentConvCreated, d.formatted(date: .abbreviated, time: .shortened))
                        }
                        metaRow(l10n.agentConvDatabase, ref.databasePath, mono: true)
                        metaRow(l10n.agentConvId, c.id, mono: true)
                    }
                    .padding(.horizontal, PharosSpacing.m - 2)
                    .padding(.vertical, PharosSpacing.s)
                    .background(
                        RoundedRectangle(cornerRadius: PharosRadius.small + 2, style: .continuous)
                            .fill(PharosColor.fill.opacity(0.55))
                    )
                    .padding(.top, 2)
                    .transition(.opacity)
                }
            }
            .padding(.horizontal, PharosSpacing.m)
            .padding(.vertical, PharosSpacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isExpanded || hovering {
                    shape.fill(PharosColor.surface.opacity(isExpanded ? 0.95 : 0.72))
                }
            }
            .overlay {
                if isExpanded {
                    shape.strokeBorder(PharosColor.separator.opacity(0.4), lineWidth: 0.5)
                }
            }
            .contentShape(shape)
            .onTapGesture(perform: onToggle)
            .onHover { hovering = $0 }
            .contextMenu {
                conversationMenu()
            }
        }
    }

    @ViewBuilder
    private func conversationMenu() -> some View {
        let entry = parentEntry
        let deletable: Bool = {
            guard let entry else { return false }
            if case .allowed = store.deleteVerdict(entry) { return true }
            return false
        }()

        if let entry {
            Button {
                store.exportSessionMarkdown(entry: entry, sessionId: c.id, defaultTitle: c.title)
            } label: {
                Label(l10n.agentExportMarkdown, systemImage: "square.and.arrow.up")
            }
        }

        Button {
            store.revealPath(ref.databasePath)
        } label: {
            Label(l10n.revealInFinder, systemImage: "folder")
        }

        if let entry, deletable {
            Divider()
            Button(role: .destructive) {
                store.confirmAndDelete(entry)
            } label: {
                Label(l10n.cleanDatabase, systemImage: "trash")
            }
        }
    }

    private func metaRow(_ label: String, _ value: String, mono: Bool = false) -> some View {
        HStack(alignment: .top, spacing: PharosSpacing.s) {
            Text(label)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textTertiary)
                .frame(width: 56, alignment: .leading)
            Text(value)
                .font(mono ? PharosFont.technical : PharosFont.caption)
                .foregroundStyle(PharosColor.textSecondary)
                .lineLimit(2)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }
}

// MARK: - Quiet Capsule Filter & Sort Bar

struct AgentDatabaseFilterBar: View {
    @Binding var scope: AgentDatabaseScope?
    @Binding var onlyOrphaned: Bool
    @Binding var sortOrder: AgentChatSortOrder
    var hasOrphaned: Bool = true

    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: PharosSpacing.s) {
            HStack(spacing: 2) {
                scopePill(nil, title: l10n.allScopes)
                scopePill(.workspace, title: l10n.agentScopeShortWorkspace)
                scopePill(.global, title: l10n.agentScopeShortGlobal)
                scopePill(.vectorCache, title: l10n.agentScopeShortCache)
            }
            .padding(2)
            .background(Capsule(style: .continuous).fill(PharosColor.fill.opacity(0.65)))

            if hasOrphaned || onlyOrphaned {
                Button {
                    if reduceMotion {
                        onlyOrphaned.toggle()
                    } else {
                        withAnimation(.easeOut(duration: 0.14)) {
                            onlyOrphaned.toggle()
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(onlyOrphaned ? PharosColor.error : PharosColor.error.opacity(0.55))
                            .frame(width: 5.5, height: 5.5)
                        Text(l10n.onlyOrphaned)
                            .font(.system(size: 11, weight: onlyOrphaned ? .semibold : .medium))
                            .foregroundStyle(onlyOrphaned ? PharosColor.error : PharosColor.textSecondary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        Capsule(style: .continuous)
                            .fill(onlyOrphaned ? PharosColor.error.opacity(0.12) : PharosColor.fill.opacity(0.65))
                    )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: PharosSpacing.xs)

            Menu {
                sortOption(.sizeDesc, title: l10n.sortBySize)
                sortOption(.mtimeDesc, title: l10n.sortByDate)
                sortOption(.nameAsc, title: l10n.sortByName)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 10, weight: .medium))
                    Text(currentSortLabel)
                        .font(.system(size: 11, weight: .medium))
                }
                .foregroundStyle(PharosColor.textSecondary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule(style: .continuous).fill(PharosColor.fill.opacity(0.75)))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private func scopePill(_ target: AgentDatabaseScope?, title: String) -> some View {
        let active = scope == target
        return Button {
            if reduceMotion {
                scope = target
            } else {
                withAnimation(.easeOut(duration: 0.14)) {
                    scope = target
                }
            }
        } label: {
            Text(title)
                .font(.system(size: 11, weight: active ? .semibold : .medium))
                .foregroundStyle(active ? PharosColor.textPrimary : PharosColor.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background {
                    if active {
                        Capsule(style: .continuous).fill(PharosColor.surface)
                    }
                }
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func sortOption(_ order: AgentChatSortOrder, title: String) -> some View {
        Button {
            sortOrder = order
        } label: {
            if sortOrder == order {
                Label(title, systemImage: "checkmark")
            } else {
                Text(title)
            }
        }
    }

    private var currentSortLabel: String {
        switch sortOrder {
        case .sizeDesc: return l10n.sortBySize
        case .mtimeDesc: return l10n.sortByDate
        case .nameAsc: return l10n.sortByName
        }
    }
}

// MARK: - Shared Small Components

struct AgentStatusBanner: View {
    let message: String
    let isSuccess: Bool
    let onDismiss: () -> Void
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        PharosBanner(kind: isSuccess ? .success : .error, text: message) {
            PharosCloseButton(help: l10n.dismiss, action: onDismiss)
        }
    }
}

struct AgentSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        PharosSearchField(text: $text, prompt: placeholder)
    }
}

struct AgentScopeBadge: View {
    let scope: AgentDatabaseScope
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let (title, icon): (String, String) = switch scope {
        case .global: (l10n.agentScopeShortGlobal, "globe")
        case .workspace: (l10n.agentScopeShortWorkspace, "folder")
        case .vectorCache: (l10n.agentScopeShortCache, "square.stack.3d.up")
        }
        PharosTag(title, systemImage: icon)
    }
}

struct AgentModeBadge: View {
    let mode: String

    var body: some View {
        let isAgent = mode.lowercased() == "agent"
        PharosTag(
            mode.uppercased(),
            tint: isAgent ? PharosColor.amber : nil,
            monospaced: true
        )
    }
}

// MARK: - Local App Icon Provider & Cache

@MainActor
final class AgentEditorIconProvider {
    static let shared = AgentEditorIconProvider()
    private var cache: [AgentEditorKind: NSImage] = [:]
    private var didSearch: Set<AgentEditorKind> = []

    private init() {}

    private static func downsample(_ source: NSImage, targetSize: NSSize = NSSize(width: 48, height: 48)) -> NSImage {
        let pixelWidth = 96
        let pixelHeight = 96
        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return source }
        guard let context = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: pixelWidth * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return source
        }

        var proposedRect = NSRect(origin: .zero, size: targetSize)
        guard let cgImage = source.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) else {
            return source
        }

        context.interpolationQuality = .high
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: pixelWidth, height: pixelHeight))

        guard let downscaledCG = context.makeImage() else { return source }
        let rep = NSBitmapImageRep(cgImage: downscaledCG)
        rep.size = targetSize
        let downsampled = NSImage(size: targetSize)
        downsampled.addRepresentation(rep)
        return downsampled
    }

    func icon(forFile path: String) -> NSImage {
        Self.downsample(NSWorkspace.shared.icon(forFile: path))
    }

    func icon(for editor: AgentEditorKind) -> NSImage? {
        if let img = cache[editor] {
            return img
        }
        if didSearch.contains(editor) {
            return cache[editor]
        }
        didSearch.insert(editor)

        if let path = editor.installedAppPath {
            let img = Self.downsample(NSWorkspace.shared.icon(forFile: path))
            cache[editor] = img
            return img
        }

        for bid in editor.bundleIdentifiers {
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bid) {
                let img = Self.downsample(NSWorkspace.shared.icon(forFile: url.path))
                cache[editor] = img
                return img
            }
        }

        let pkgIcon: NSImage
        if #available(macOS 12.0, *) {
            pkgIcon = Self.downsample(NSWorkspace.shared.icon(for: UTType.package))
        } else {
            pkgIcon = Self.downsample(NSWorkspace.shared.icon(forFileType: "pkg"))
        }
        cache[editor] = pkgIcon
        return pkgIcon
    }
}

// MARK: - Native App Icon View

struct AgentEditorIconView: View {
    let editor: AgentEditorKind
    var customAppPath: String? = nil
    var size: CGFloat = 20
    var isOrphaned: Bool = false

    var body: some View {
        let nsImage: NSImage? = {
            if let customPath = customAppPath, FileManager.default.fileExists(atPath: customPath) {
                return AgentEditorIconProvider.shared.icon(forFile: customPath)
            }
            return AgentEditorIconProvider.shared.icon(for: editor)
        }()

        let corner = max(4, size * 0.22)
        if let nsImage {
            Image(nsImage: nsImage)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(isOrphaned ? PharosColor.error.opacity(0.6) : PharosColor.separator.opacity(0.35), lineWidth: 0.5)
                )
        } else {
            Image(systemName: editor.systemImage)
                .font(.system(size: max(8, size * 0.5)))
                .foregroundStyle(isOrphaned ? PharosColor.error : PharosColor.textSecondary)
                .frame(width: size, height: size)
                .background(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .fill(isOrphaned ? PharosColor.error.opacity(0.12) : PharosColor.fill)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: corner, style: .continuous)
                        .strokeBorder(isOrphaned ? PharosColor.error.opacity(0.4) : PharosColor.separator.opacity(0.35), lineWidth: 0.5)
                )
        }
    }
}
