import AppKit
import SwiftUI
import PharosCore

/// Overview (all editors) and detail (one editor) are separate pages: the detail page
/// replaces the overview entirely, so other editors' cards never appear below it.
struct AgentChatView: View {
    @ObservedObject private var store = AgentChatStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let editor = store.selectedEditor {
                AgentEditorDetailPage(
                    editor: editor,
                    customName: store.selectedCustomName,
                    customAppPath: store.selectedCustomAppPath
                )
                .id(store.selectedCustomName ?? editor.rawValue)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 0.985, anchor: .center)),
                            removal: .opacity.combined(with: .scale(scale: 0.985, anchor: .center))
                        )
                )
            } else {
                AgentOverviewPage()
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.992, anchor: .center)),
                                removal: .opacity.combined(with: .scale(scale: 0.992, anchor: .center))
                            )
                    )
            }
        }
        .clipped()
        .animation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.96), value: store.selectedEditor)
        .onAppear { store.scanIfNeeded() }
        .onExitCommand {
            store.resetSelection()
        }
        .sheet(item: $store.optimizingEntry) { entry in
            AgentOptimizationView(entry: entry)
        }
        .sheet(item: $store.relocatingEntry) { entry in
            AgentRelocationView(entry: entry)
        }
    }
}

// MARK: - Overview Page

private struct AgentOverviewPage: View {
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showInactive = false

    var body: some View {
        PharosPage {
            header
        } content: {
            if let msg = store.statusMessage {
                AgentStatusBanner(message: msg, isSuccess: store.isSuccessMessage) {
                    store.statusMessage = nil
                }
            }

            if store.summaries.isEmpty {
                emptyOrLoading
            } else {
                AgentStorageMosaicView()
                editorsSection
                if store.isOverviewFiltering {
                    searchResultsSection
                }
            }
        }
    }

    private var header: some View {
        PharosPageHeader(title: l10n.agentChatTitle) {
            HStack(spacing: PharosSpacing.s) {
                AgentViewfinderHUD()

                if store.orphanedCount > 0 {
                    PharosConfirmButton(
                        title: l10n.cleanOrphaned,
                        systemImage: "trash",
                        confirmTitle: l10n.cleanOrphanedConfirm
                    ) {
                        store.cleanAllOrphaned()
                    }
                    .help(l10n.cleanOrphanedHelp)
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

    @ViewBuilder
    private var emptyOrLoading: some View {
        PharosCard {
            if store.isScanning {
                HStack(spacing: PharosSpacing.s) {
                    ProgressView().controlSize(.small)
                    Text(l10n.loading)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
                .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                PharosEmptyState(
                    title: l10n.noAgentDbsFound,
                    systemImage: "bubble.left.and.text.bubble.right",
                    message: l10n.noAgentDbsFoundDesc
                ) {
                    PharosActionButton(l10n.agentAddCustomAppShort, systemImage: "plus") {
                        store.addCustomApplication()
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: Editors Archive Gallery

    private var editorsSection: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            PharosSectionHeader(title: l10n.agentEditorsHeader, systemImage: "square.grid.2x2") {
                HStack(spacing: PharosSpacing.s) {
                    PharosSearchField(text: $store.searchQuery, prompt: l10n.searchDatabasesPlaceholder)
                        .frame(minWidth: 160, maxWidth: 230)

                    PharosActionButton(l10n.agentAddCustomAppShort, systemImage: "plus") {
                        store.addCustomApplication()
                    }
                    .controlSize(.small)
                    .help(l10n.agentAddCustomAppHelp)
                }
            }
            .padding(.horizontal, PharosSpacing.xs)

            switch store.editorLayout {
            case .grid: editorGrid
            case .strip: editorStrip
            }

            if !store.inactiveEditors.isEmpty {
                inactiveEditorsShelf
            }
        }
    }

    private var editorGrid: some View {
        let ordered = AgentStorageTreemap.ordered(store.summaries)
        return AgentUnifiedEditorBento(
            summaries: ordered,
            totalStorageBytes: max(1, store.totalSize),
            topEntryProvider: { topEntry(for: $0) },
            isInstalledProvider: { store.isInstalled($0.editor, customAppPath: $0.customAppPath) },
            onSelect: { store.selectEditor($0) },
            onOptimize: { entry in store.optimizingEntry = entry }
        )
    }

    private func topEntry(for summary: AgentEditorSummary) -> AgentDatabaseEntry? {
        store.entries
            .filter { entry in
                guard entry.editor == summary.editor else { return false }
                if summary.editor == .custom {
                    return entry.customEditorName == summary.customEditorName
                }
                return true
            }
            .max { $0.fileSizeBytes < $1.fileSizeBytes }
    }

    private var editorStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: PharosSpacing.s) {
                ForEach(store.summaries) { summary in
                    Button {
                        store.selectEditor(summary)
                    } label: {
                        HStack(spacing: PharosSpacing.s) {
                            AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 18)
                            Text(summary.displayName)
                                .font(PharosFont.caption.weight(.medium))
                                .foregroundStyle(PharosColor.textPrimary)
                                .lineLimit(1)
                            Text(ByteFormat.disk(summary.totalBytes))
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(PharosColor.textSecondary)
                            if summary.orphanedCount > 0 {
                                Circle()
                                    .fill(PharosColor.error)
                                    .frame(width: 5.5, height: 5.5)
                            }
                        }
                        .padding(.horizontal, PharosSpacing.m - 2)
                        .padding(.vertical, PharosSpacing.s - 1)
                        .pharosSurfaceCard(cornerRadius: PharosRadius.control)
                        .contentShape(RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .fixedSize()
                    .help("\(summary.displayName) · \(l10n.agentDbCount(summary.databaseCount)) · \(summary.conversationCount) \(l10n.conversationsCountLabel)")
                }
            }
            .padding(.vertical, PharosSpacing.xxs)
        }
    }

    private var inactiveEditorsShelf: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.s) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    showInactive.toggle()
                }
            } label: {
                HStack(spacing: PharosSpacing.xs + 2) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .rotationEffect(.degrees(showInactive ? 90 : 0))
                    Text(l10n.agentInactiveEditorsHeader(store.inactiveEditors.count))
                        .font(PharosFont.caption)
                }
                .foregroundStyle(PharosColor.textTertiary)
                .padding(.horizontal, PharosSpacing.xs)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showInactive {
                PharosFlow(spacing: PharosSpacing.s - 2, minColumnWidth: 110) {
                    ForEach(store.inactiveEditors) { ed in
                        HStack(spacing: 5) {
                            AgentEditorIconView(editor: ed, size: 14)
                            Text(ed.displayName)
                                .font(PharosFont.caption)
                                .foregroundStyle(PharosColor.textSecondary)
                            if store.isInstalled(ed) {
                                Circle()
                                    .fill(PharosColor.success)
                                    .frame(width: 5, height: 5)
                                    .help(l10n.appInstalled)
                            }
                        }
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, PharosSpacing.xs)
                        .background(Capsule(style: .continuous).fill(PharosColor.fill.opacity(0.65)))
                    }
                }
                .padding(.horizontal, PharosSpacing.xs)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(.top, PharosSpacing.xs)
    }

    // MARK: Cross-editor Search Results (non-tabular Archive Deck)

    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            PharosSectionHeader(title: "\(l10n.agentSearchResults) (\(store.filteredEntries.count))", systemImage: "magnifyingglass")
                .padding(.horizontal, PharosSpacing.xs)

            AgentDatabaseFilterBar(
                scope: $store.selectedScope,
                onlyOrphaned: $store.showOnlyOrphaned,
                sortOrder: $store.sortOrder,
                hasOrphaned: store.orphanedCount > 0
            )
            .padding(.horizontal, PharosSpacing.xs)

            if store.filteredEntries.isEmpty {
                PharosCard {
                    PharosEmptyState(
                        title: l10n.agentDbNoMatch,
                        systemImage: "magnifyingglass"
                    )
                }
            } else {
                AgentDatabaseDeck(
                    entries: store.filteredEntries,
                    showsEditor: true,
                    query: store.searchQuery
                )
            }
        }
    }
}

// MARK: - Inline Viewfinder HUD (Matches DashboardViewfinderHUD)

private struct AgentViewfinderHUD: View {
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        HStack(alignment: .center, spacing: PharosSpacing.s) {
            HStack(spacing: 5) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                Text(ByteFormat.disk(store.totalSize))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(PharosColor.textPrimary)
                    .pharosNumericTextTransition()
            }

            hudDot

            Text(l10n.agentHudDbsAndSessions(store.totalDatabases, store.totalConversations))
                .font(.system(size: 11.5).monospacedDigit())
                .foregroundStyle(PharosColor.textSecondary)
                .pharosNumericTextTransition()

            if store.orphanedCount > 0 {
                hudDot

                HStack(spacing: 4) {
                    Circle()
                        .fill(PharosColor.error)
                        .frame(width: 5.5, height: 5.5)
                    Text("\(store.orphanedCount)")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(PharosColor.error)
                        .pharosNumericTextTransition()
                }
                .help("\(l10n.agentHudOrphaned(store.orphanedCount, size: ByteFormat.short(store.orphanedSize))) · \(l10n.orphanedWarning)")
            }
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, PharosSpacing.m)
        .padding(.vertical, PharosSpacing.xs + 2)
        .pharosSurfaceCard()
    }

    private var hudDot: some View {
        Circle()
            .fill(PharosColor.textTertiary.opacity(0.45))
            .frame(width: 2.5, height: 2.5)
    }
}

// MARK: - Native SwiftUI Proportional Horizontal Layout (Zero GeometryReader Jitter)

/// macOS 12+ wrapper around `ProportionalHStackLayout` (uses exact proportional widths on macOS 13+
/// and falls back cleanly to an equal-width HStack on macOS 12).
struct ProportionalHStack<Content: View>: View {
    let weights: [Double]
    var spacing: CGFloat = PharosSpacing.m
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(macOS 13.0, *) {
            ProportionalHStackLayout(weights: weights, spacing: spacing) {
                content()
            }
        } else {
            HStack(spacing: spacing) {
                content()
            }
        }
    }
}

@available(macOS 13.0, *)
struct ProportionalHStackLayout: Layout {
    let weights: [Double]
    var spacing: CGFloat = PharosSpacing.m

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let totalWidth = proposal.width ?? 680
        let available = max(0, totalWidth - spacing * CGFloat(max(0, subviews.count - 1)))
        let norm = normalizedWeights(count: subviews.count)
        var maxHeight: CGFloat = 0
        for (idx, subview) in subviews.enumerated() {
            let w = available * norm[idx]
            let size = subview.sizeThatFits(ProposedViewSize(width: w, height: proposal.height))
            maxHeight = max(maxHeight, size.height)
        }
        return CGSize(width: totalWidth, height: maxHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard !subviews.isEmpty else { return }
        let available = max(0, bounds.width - spacing * CGFloat(max(0, subviews.count - 1)))
        let norm = normalizedWeights(count: subviews.count)
        var x = bounds.minX
        for (idx, subview) in subviews.enumerated() {
            let w = available * norm[idx]
            subview.place(
                at: CGPoint(x: x, y: bounds.minY),
                anchor: .topLeading,
                proposal: ProposedViewSize(width: w, height: bounds.height)
            )
            x += w + spacing
        }
    }

    private func normalizedWeights(count: Int) -> [Double] {
        guard count > 0 else { return [] }
        if weights.count == count {
            let sum = weights.reduce(0, +)
            if sum > 0 { return weights.map { $0 / sum } }
        }
        return Array(repeating: 1.0 / Double(count), count: count)
    }
}

// MARK: - Unified Interlocking Proportional Editor Bento (One Seamless Visual Field)

private struct AgentUnifiedEditorBento: View {
    let summaries: [AgentEditorSummary]
    let totalStorageBytes: UInt64
    let topEntryProvider: (AgentEditorSummary) -> AgentDatabaseEntry?
    let isInstalledProvider: (AgentEditorSummary) -> Bool
    let onSelect: (AgentEditorSummary) -> Void
    let onOptimize: (AgentDatabaseEntry) -> Void

    @State private var containerWidth: CGFloat = 700

    private static let interlockMinWidth: CGFloat = 600
    private static let heroHeight: CGFloat = 224
    private static let companionHeight: CGFloat = 106 // 106 + 12 + 106 == 224 exact lock

    var body: some View {
        let rows = AgentBentoLayout.plan(summaries, weightOf: \.totalBytes)
        let maxStorageBytes = max(UInt64(1), summaries.map(\.totalBytes).max() ?? 1)
        let isWide = containerWidth >= Self.interlockMinWidth

        VStack(alignment: .leading, spacing: PharosSpacing.m) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                switch row {
                case .soloHero(let summary):
                    card(summary, tier: .hero, maxStorageBytes: maxStorageBytes)
                        .frame(minHeight: 204)

                case .weightedPair(let left, let right, let leftFrac):
                    if isWide {
                        ProportionalHStack(weights: [leftFrac, 1 - leftFrac], spacing: PharosSpacing.m) {
                            card(left, tier: .hero, maxStorageBytes: maxStorageBytes)
                            card(right, tier: .companionTop, maxStorageBytes: maxStorageBytes)
                        }
                        .frame(height: Self.heroHeight)
                    } else {
                        VStack(spacing: PharosSpacing.m) {
                            card(left, tier: .hero, maxStorageBytes: maxStorageBytes)
                            card(right, tier: .companionTop, maxStorageBytes: maxStorageBytes)
                        }
                    }

                case .interlockingHero(let lead, let topRight, let bottomRight, let leadFrac):
                    if isWide {
                        ProportionalHStack(weights: [leadFrac, 1 - leadFrac], spacing: PharosSpacing.m) {
                            card(lead, tier: .hero, maxStorageBytes: maxStorageBytes)
                                .frame(height: Self.heroHeight)

                            VStack(spacing: PharosSpacing.m) {
                                card(topRight, tier: .companionTop, maxStorageBytes: maxStorageBytes)
                                    .frame(height: Self.companionHeight)
                                card(bottomRight, tier: .companionBottom, maxStorageBytes: maxStorageBytes)
                                    .frame(height: Self.companionHeight)
                            }
                        }
                        .frame(height: Self.heroHeight)
                    } else {
                        VStack(spacing: PharosSpacing.m) {
                            card(lead, tier: .hero, maxStorageBytes: maxStorageBytes)
                            HStack(spacing: PharosSpacing.m) {
                                card(topRight, tier: .companionTop, maxStorageBytes: maxStorageBytes)
                                card(bottomRight, tier: .companionBottom, maxStorageBytes: maxStorageBytes)
                            }
                        }
                    }

                case .weightedRow(let weighted):
                    if isWide || weighted.count <= 2 {
                        ProportionalHStack(weights: weighted.map(\.weightFraction), spacing: PharosSpacing.m) {
                            ForEach(weighted) { w in
                                card(w.item, tier: .medium, maxStorageBytes: maxStorageBytes)
                                    .frame(height: 94)
                            }
                        }
                        .frame(height: 94)
                    } else {
                        VStack(spacing: PharosSpacing.m) {
                            ForEach(weighted) { w in
                                card(w.item, tier: .medium, maxStorageBytes: maxStorageBytes)
                                    .frame(height: 86)
                            }
                        }
                    }

                case .compactRow(let items):
                    if isWide {
                        HStack(spacing: PharosSpacing.m) {
                            ForEach(items) { summary in
                                card(summary, tier: .compact, maxStorageBytes: maxStorageBytes)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 74)
                            }
                        }
                    } else {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: PharosSpacing.m), GridItem(.flexible(), spacing: PharosSpacing.m)],
                            spacing: PharosSpacing.m
                        ) {
                            ForEach(items) { summary in
                                card(summary, tier: .compact, maxStorageBytes: maxStorageBytes)
                                    .frame(height: 74)
                            }
                        }
                    }
                }
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: AgentOverviewBentoWidthKey.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(AgentOverviewBentoWidthKey.self) { width in
            if abs(width - containerWidth) > 2 {
                containerWidth = width
            }
        }
    }

    private func card(
        _ summary: AgentEditorSummary,
        tier: AgentEditorBentoCard.Tier,
        maxStorageBytes: UInt64
    ) -> some View {
        AgentEditorBentoCard(
            summary: summary,
            tier: tier,
            maxStorageBytes: maxStorageBytes,
            topEntry: tier == .hero || tier == .companionTop || tier == .companionBottom ? topEntryProvider(summary) : nil,
            totalStorageBytes: totalStorageBytes,
            isInstalled: isInstalledProvider(summary),
            onSelect: { onSelect(summary) },
            onOptimize: onOptimize
        )
    }
}

private struct AgentOverviewBentoWidthKey: PreferenceKey {
    static var defaultValue: CGFloat = 700
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

// MARK: - Size-Driven Surface Depth Palette (Pure Background Differentiation, Zero Graphic Noise)

struct AgentBentoSurfaceTone {
    let background: Color
    let depth: Double
    let usesLightInk: Bool
    let isObsidianLightMode: Bool

    /// Threshold in normalized [0, 1] storage depth where light mode transitions
    /// from deep architectural stone to matte obsidian with white ink (skipping low-contrast mid-grays).
    private static let obsidianThreshold: Double = 0.92

    /// Maps actual storage size (`bytes` vs `maxBytes`) to a continuous surface tone
    /// and guaranteed-contrast ink polarity.
    static func resolve(
        bytes: UInt64,
        maxBytes: UInt64,
        scheme: ColorScheme,
        isOrphaned: Bool = false,
        isEncrypted: Bool = false
    ) -> AgentBentoSurfaceTone {
        let depth = AgentStorageDepth.intensity(bytes: bytes, maxBytes: maxBytes)

        if isOrphaned {
            if scheme == .dark {
                let r = 0.195 + 0.110 * depth
                let g = 0.135 + 0.030 * depth
                let b = 0.138 + 0.032 * depth
                return AgentBentoSurfaceTone(
                    background: Color(red: r, green: g, blue: b),
                    depth: depth,
                    usesLightInk: true,
                    isObsidianLightMode: false
                )
            } else {
                let r = 0.994 - 0.039 * depth
                let g = 0.962 - 0.087 * depth
                let b = 0.962 - 0.087 * depth
                return AgentBentoSurfaceTone(
                    background: Color(red: r, green: g, blue: b),
                    depth: depth,
                    usesLightInk: false,
                    isObsidianLightMode: false
                )
            }
        }

        if scheme == .dark {
            // Dark mode: tiny databases recede toward the 0.118 canvas; massive archives lift into warm graphite.
            let base = 0.140 + 0.138 * depth
            let bg: Color = isEncrypted
                ? Color(red: base - 0.008, green: base - 0.002, blue: base + 0.020)
                : Color(white: base)
            return AgentBentoSurfaceTone(
                background: bg,
                depth: depth,
                usesLightInk: true,
                isObsidianLightMode: false
            )
        }

        // Light mode: dominant multi-MB/GB anchor(s) step cleanly into matte obsidian;
        // all smaller peers flow continuously from rich stone (0.80) up to crisp paper (0.998).
        if depth >= obsidianThreshold {
            let t = min(1.0, max(0.0, (depth - obsidianThreshold) / (1.0 - obsidianThreshold)))
            let base = 0.210 - 0.070 * t
            let bg: Color = isEncrypted
                ? Color(red: base - 0.006, green: base, blue: base + 0.022)
                : Color(white: base)
            return AgentBentoSurfaceTone(
                background: bg,
                depth: depth,
                usesLightInk: true,
                isObsidianLightMode: true
            )
        }

        let u = min(1.0, max(0.0, depth / obsidianThreshold))
        let curved = pow(u, 0.92)
        let base = 0.998 - 0.198 * curved
        let bg: Color = isEncrypted
            ? Color(red: base - 0.014, green: base - 0.004, blue: min(1.0, base + 0.012))
            : Color(white: base)
        return AgentBentoSurfaceTone(
            background: bg,
            depth: depth,
            usesLightInk: false,
            isObsidianLightMode: false
        )
    }

    var primaryText: Color {
        usesLightInk ? Color.white.opacity(0.96) : PharosColor.textPrimary
    }

    var secondaryText: Color {
        usesLightInk ? Color.white.opacity(0.64) : PharosColor.textSecondary
    }

    var tertiaryText: Color {
        usesLightInk ? Color.white.opacity(0.48) : PharosColor.textTertiary
    }

    var insetFill: Color {
        usesLightInk ? Color.white.opacity(0.085) : Color.black.opacity(0.045)
    }

    var primaryButtonFill: Color {
        usesLightInk ? Color.white.opacity(0.94) : PharosColor.accentFill
    }

    var primaryButtonText: Color {
        usesLightInk ? Color(white: 0.10) : PharosColor.onAccent
    }

    var secondaryButtonFill: Color {
        usesLightInk ? Color.white.opacity(0.14) : Color.black.opacity(0.065)
    }

    func borderColor(hovering: Bool, isSelected: Bool, contrast: ColorSchemeContrast, scheme: ColorScheme) -> Color {
        if usesLightInk {
            if isSelected { return Color.white.opacity(0.46) }
            return Color.white.opacity(hovering ? 0.24 : (scheme == .dark ? 0.13 : 0.09))
        }
        if isSelected {
            return PharosColor.textPrimary.opacity(0.36)
        }
        return PharosColor.separator.opacity(hovering ? 0.58 : (contrast == .increased ? 0.85 : 0.30))
    }
}

// MARK: - Clean Size-Depth Editor Bento Card (Minimal Typography, Zero Noisy Icons)

private struct AgentEditorBentoCard: View {
    enum Tier { case hero, companionTop, companionBottom, medium, compact }

    let summary: AgentEditorSummary
    let tier: Tier
    let maxStorageBytes: UInt64
    let topEntry: AgentDatabaseEntry?
    let totalStorageBytes: UInt64
    let isInstalled: Bool
    let onSelect: () -> Void
    let onOptimize: (AgentDatabaseEntry) -> Void

    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false

    private var sharePercent: Int {
        guard totalStorageBytes > 0 else { return 0 }
        return Int((Double(summary.totalBytes) / Double(totalStorageBytes) * 100).rounded())
    }

    private var canOptimizeTop: Bool {
        guard let topEntry, !topEntry.isEncrypted else { return false }
        return topEntry.fileSizeBytes > 50_000_000 || topEntry.editor == .openCode || topEntry.editor == .cursor
    }

    private var isFullyOrphaned: Bool {
        summary.databaseCount > 0 && summary.orphanedCount == summary.databaseCount
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous)
        let tone = AgentBentoSurfaceTone.resolve(
            bytes: summary.totalBytes,
            maxBytes: maxStorageBytes,
            scheme: scheme,
            isOrphaned: isFullyOrphaned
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
                tone.borderColor(hovering: hovering, isSelected: false, contrast: contrast, scheme: scheme),
                lineWidth: 0.5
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
        .help("\(summary.displayName) · \(ByteFormat.disk(summary.totalBytes)) · \(l10n.agentHudDbsAndSessions(summary.databaseCount, summary.conversationCount))")
    }

    private func heroBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.s + 2) {
            HStack(alignment: .center, spacing: PharosSpacing.m) {
                AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 36)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(summary.displayName)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(tone.primaryText)
                            .lineLimit(1)
                        if isInstalled {
                            Circle().fill(PharosColor.success).frame(width: 5.5, height: 5.5)
                        }
                    }
                    Text(l10n.agentHudDbsAndSessions(summary.databaseCount, summary.conversationCount))
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(tone.secondaryText)
                        .lineLimit(1)
                }

                Spacer(minLength: PharosSpacing.xs)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(ByteFormat.disk(summary.totalBytes))
                        .font(.system(size: 27, weight: .semibold).monospacedDigit())
                        .foregroundStyle(tone.primaryText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    if sharePercent > 0 {
                        Text("\(sharePercent)%")
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(tone.tertiaryText)
                    }
                }
            }

            if let topEntry {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: PharosSpacing.s) {
                        Text(topEntry.workspaceName)
                            .font(PharosFont.caption.weight(.medium))
                            .foregroundStyle(tone.primaryText.opacity(0.92))
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Spacer()
                        Text(ByteFormat.disk(topEntry.fileSizeBytes))
                            .font(PharosFont.captionDigits.weight(.semibold))
                            .foregroundStyle(tone.secondaryText)
                    }

                    if let recent = topEntry.conversations.first {
                        Text(recent.title)
                            .font(PharosFont.caption)
                            .foregroundStyle(tone.tertiaryText)
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, PharosSpacing.m)
                .padding(.vertical, PharosSpacing.s)
                .background(
                    RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
                        .fill(tone.insetFill)
                )
            }

            Spacer(minLength: 0)

            HStack(spacing: PharosSpacing.s) {
                Button(action: onSelect) {
                    Text(l10n.agentOpenArchive)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(tone.primaryButtonText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5.5)
                        .background(Capsule(style: .continuous).fill(tone.primaryButtonFill))
                }
                .buttonStyle(.plain)

                if let topEntry, canOptimizeTop {
                    Button {
                        onOptimize(topEntry)
                    } label: {
                        Text(l10n.agentDeepDiagnostics)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(tone.primaryText.opacity(0.9))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 5.5)
                            .background(Capsule(style: .continuous).fill(tone.secondaryButtonFill))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if summary.orphanedCount > 0 {
                    Text("\(summary.orphanedCount) \(l10n.orphanedWorkspaces)")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(tone.usesLightInk ? PharosColor.amber : PharosColor.error)
                }
            }
        }
        .padding(PharosSpacing.l)
    }

    private func companionBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            HStack(spacing: PharosSpacing.s) {
                AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 22)
                Text(summary.displayName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                if isInstalled {
                    Circle().fill(PharosColor.success).frame(width: 5, height: 5)
                }
                Spacer(minLength: 4)
                if sharePercent > 0 {
                    Text("\(sharePercent)%")
                        .font(PharosFont.captionDigits)
                        .foregroundStyle(tone.tertiaryText)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                Text(ByteFormat.disk(summary.totalBytes))
                    .font(.system(size: 20, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(l10n.agentHudDbsAndSessions(summary.databaseCount, summary.conversationCount))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(summary.orphanedCount > 0 ? (tone.usesLightInk ? PharosColor.amber : PharosColor.error) : tone.secondaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, PharosSpacing.m + 3)
        .padding(.vertical, PharosSpacing.m)
    }

    private func mediumBody(_ tone: AgentBentoSurfaceTone) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
            HStack(spacing: PharosSpacing.s) {
                AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 20)
                Text(summary.displayName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if summary.orphanedCount > 0 {
                    Circle().fill(tone.usesLightInk ? PharosColor.amber : PharosColor.error).frame(width: 5.5, height: 5.5)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.xs) {
                Text(ByteFormat.disk(summary.totalBytes))
                    .font(.system(size: 17.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(l10n.agentDbCount(summary.databaseCount))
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
            HStack(spacing: 6) {
                AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 17)
                Text(summary.displayName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 2)
                if summary.orphanedCount > 0 {
                    Circle().fill(tone.usesLightInk ? PharosColor.amber : PharosColor.error).frame(width: 5, height: 5)
                }
            }

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(ByteFormat.disk(summary.totalBytes))
                    .font(.system(size: 14, weight: .semibold).monospacedDigit())
                    .foregroundStyle(tone.primaryText)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Text(l10n.agentDbCount(summary.databaseCount))
                    .font(.system(size: 10).monospacedDigit())
                    .foregroundStyle(tone.tertiaryText)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, PharosSpacing.m)
        .padding(.vertical, PharosSpacing.s + 2)
    }
}

// MARK: - Stone Storage Mosaic (Matches ProjectMemoryTreemapView)

typealias AgentStorageChartView = AgentStorageMosaicView

struct AgentStorageMosaicView: View {
    @ObservedObject private var store = AgentChatStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var mode: Mode = .byEditor
    @State private var hoveredID: String? = nil
    @ScaledMetric(relativeTo: .caption) private var labelMinimumSide: CGFloat = 20
    @ScaledMetric(relativeTo: .body) private var detailMinimumHeight: CGFloat = 46
    @ScaledMetric(relativeTo: .body) private var mosaicHeight: CGFloat = 188

    enum Mode: Hashable { case byEditor, byScope }

    var body: some View {
        let summaries = AgentStorageTreemap.ordered(store.summaries)
        let hovered = summaries.first { $0.id == hoveredID }
        let totalBytes = max(1, store.totalSize)

        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            PharosSectionHeader(title: l10n.editorStorageChart, systemImage: "square.split.2x2") {
                HStack(spacing: PharosSpacing.s) {
                    if let hovered, !store.chartCollapsed, mode == .byEditor {
                        let pct = Int((Double(hovered.totalBytes) / Double(totalBytes) * 100).rounded())
                        HStack(spacing: PharosSpacing.xs + 2) {
                            Text(hovered.displayName)
                                .foregroundStyle(PharosColor.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Text("\(ByteFormat.disk(hovered.totalBytes)) (\(pct)%)")
                                .fontWeight(.semibold)
                                .monospacedDigit()
                        }
                        .font(PharosFont.caption)
                        .transition(.opacity)
                    }

                    if !store.chartCollapsed {
                        AgentCapsuleSwitch(
                            selection: $mode,
                            options: [
                                (.byEditor, l10n.agentMosaicByEditor),
                                (.byScope, l10n.agentMosaicByScope)
                            ]
                        )
                    }

                    PharosIconButton(
                        systemImage: store.chartCollapsed ? "chevron.down" : "chevron.up",
                        help: store.chartCollapsed ? l10n.agentChartExpand : l10n.agentChartCollapse
                    ) {
                        if reduceMotion {
                            store.chartCollapsed.toggle()
                        } else {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                store.chartCollapsed.toggle()
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, PharosSpacing.xs)

            if store.chartCollapsed {
                collapsedRibbon(summaries: summaries, totalBytes: totalBytes)
            } else if mode == .byEditor {
                stoneMosaic(summaries: summaries, totalBytes: totalBytes)
            } else {
                scopeBreakdownCard(summaries: summaries)
            }
        }
    }

    private func collapsedRibbon(summaries: [AgentEditorSummary], totalBytes: UInt64) -> some View {
        let stones = ProjectMemoryStonePalette.stones(count: summaries.count, scheme: scheme)
        return PharosCard(padding: PharosSpacing.m) {
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                GeometryReader { geo in
                    HStack(spacing: 1.5) {
                        ForEach(Array(summaries.enumerated()), id: \.element.id) { index, summary in
                            Button {
                                store.selectEditor(summary)
                            } label: {
                                Rectangle()
                                    .fill(stones[index].fill)
                            }
                            .buttonStyle(.plain)
                            .frame(width: max(4, (geo.size.width - CGFloat(max(0, summaries.count - 1)) * 1.5) * (Double(summary.totalBytes) / Double(totalBytes))))
                            .help("\(summary.displayName) · \(ByteFormat.disk(summary.totalBytes))")
                        }
                    }
                }
                .frame(height: 10)
                .clipShape(Capsule(style: .continuous))

                HStack(spacing: PharosSpacing.m) {
                    ForEach(Array(summaries.prefix(5).enumerated()), id: \.element.id) { index, summary in
                        Button {
                            store.selectEditor(summary)
                        } label: {
                            HStack(spacing: 5) {
                                Circle().fill(stones[index].fill).frame(width: 7, height: 7)
                                    .overlay(Circle().strokeBorder(PharosColor.separator.opacity(0.6), lineWidth: 0.5))
                                Text(summary.displayName)
                                    .font(PharosFont.caption)
                                    .foregroundStyle(PharosColor.textSecondary)
                                Text(ByteFormat.disk(summary.totalBytes))
                                    .font(PharosFont.captionDigits)
                                    .foregroundStyle(PharosColor.textTertiary)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                }
            }
        }
    }

    private func stoneMosaic(summaries: [AgentEditorSummary], totalBytes: UInt64) -> some View {
        PharosCard(padding: 0) {
            GeometryReader { geometry in
                let bounds = CGRect(origin: .zero, size: geometry.size)
                let tiles = AgentStorageTreemap.tiles(for: summaries, in: bounds).filter {
                    $0.frame.width >= 1 && $0.frame.height >= 1
                }
                let stones = ProjectMemoryStonePalette.stones(count: tiles.count, scheme: scheme)
                ZStack(alignment: .topLeading) {
                    ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tile in
                        mosaicStone(tile, style: stones[index], totalBytes: totalBytes)
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
            }
            .frame(height: mosaicHeight)
            .clipShape(RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous))
        }
    }

    private func mosaicStone(
        _ tile: AgentStorageTreemap.Tile,
        style: ProjectMemoryStonePalette.Stone,
        totalBytes: UInt64
    ) -> some View {
        let summary = tile.summary
        let isHovered = hoveredID == tile.id
        let sizeText = ByteFormat.disk(summary.totalBytes)
        let pct = Int((Double(summary.totalBytes) / Double(totalBytes) * 100).rounded())
        let borderOpacity = contrast == .increased ? 0.5 : (isHovered ? 0.45 : 0.22)
        let showsLabel = min(tile.frame.width, tile.frame.height) >= labelMinimumSide

        return Button {
            store.selectEditor(summary)
        } label: {
            Rectangle()
                .fill(style.fill)
                .overlay {
                    if isHovered {
                        Rectangle().fill(style.ink.opacity(0.06))
                    }
                }
                .overlay(alignment: .topLeading) {
                    if showsLabel {
                        mosaicLabel(summary: summary, sizeText: sizeText, tileSize: tile.frame.size, ink: style.ink)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if summary.orphanedCount > 0 && tile.frame.width >= 26 && tile.frame.height >= 26 {
                        Circle()
                            .fill(PharosColor.error)
                            .frame(width: 6, height: 6)
                            .padding(PharosSpacing.s - 2)
                    }
                }
                .overlay {
                    Rectangle().strokeBorder(style.ink.opacity(borderOpacity), lineWidth: 0.5)
                }
                .overlay(alignment: .bottom) {
                    if isHovered {
                        Rectangle()
                            .fill(style.ink.opacity(0.75))
                            .frame(height: min(PharosSpacing.xxs, tile.frame.height))
                    }
                }
                .frame(width: tile.frame.width, height: tile.frame.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { inside in
            if inside {
                hoveredID = tile.id
            } else if hoveredID == tile.id {
                hoveredID = nil
            }
        }
        .help("\(summary.displayName) · \(sizeText) (\(pct)%) · \(l10n.agentDbCount(summary.databaseCount))")
        .accessibilityLabel(summary.displayName)
        .accessibilityValue("\(sizeText), \(pct)%")
        .position(x: tile.frame.midX, y: tile.frame.midY)
    }

    private func mosaicLabel(summary: AgentEditorSummary, sizeText: String, tileSize: CGSize, ink: Color) -> some View {
        let compactName = Text(summary.displayName)
            .font(PharosFont.caption.weight(.medium))
            .foregroundStyle(ink)
            .lineLimit(1)
            .fixedSize()
        let initial = Text(String(summary.displayName.prefix(1)))
            .font(PharosFont.caption.weight(.semibold))
            .foregroundStyle(ink)
            .fixedSize()

        return Group {
            if #available(macOS 13.0, *) {
                ViewThatFits {
                    if tileSize.height >= detailMinimumHeight && tileSize.width >= 96 {
                        VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                            HStack(spacing: PharosSpacing.xs + 2) {
                                if tileSize.width >= 120 && tileSize.height >= 64 {
                                    AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 18)
                                }
                                Text(summary.displayName)
                                    .font(PharosFont.rowLabel.weight(.semibold))
                                    .foregroundStyle(ink)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: tileSize.width - 2 * PharosSpacing.s, alignment: .leading)

                            Text(sizeText)
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(ink.opacity(0.82))
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .fixedSize()
                        .padding(.horizontal, PharosSpacing.s + 2)
                        .padding(.vertical, PharosSpacing.s)
                    }

                    if tileSize.height >= detailMinimumHeight {
                        VStack(alignment: .leading, spacing: PharosSpacing.xxs) {
                            compactName
                            Text(sizeText)
                                .font(PharosFont.captionDigits)
                                .foregroundStyle(ink.opacity(0.8))
                                .lineLimit(1)
                                .fixedSize()
                        }
                        .fixedSize()
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, PharosSpacing.xs)
                    }

                    compactName
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, PharosSpacing.xxs)

                    initial
                        .padding(.horizontal, PharosSpacing.xs)
                        .padding(.vertical, PharosSpacing.xxs)

                    Color.clear.frame(width: 0, height: 0)
                }
            } else {
                if tileSize.height >= detailMinimumHeight && tileSize.width >= 96 {
                    VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                        Text(summary.displayName)
                            .font(PharosFont.rowLabel.weight(.semibold))
                            .foregroundStyle(ink)
                            .lineLimit(1)
                        Text(sizeText)
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(ink.opacity(0.82))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, PharosSpacing.s + 2)
                    .padding(.vertical, PharosSpacing.s)
                } else if tileSize.width >= 56 && tileSize.height >= 24 {
                    compactName
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, PharosSpacing.xxs)
                } else if min(tileSize.width, tileSize.height) >= 22 {
                    initial
                        .padding(.horizontal, PharosSpacing.xs)
                        .padding(.vertical, PharosSpacing.xxs)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func scopeBreakdownCard(summaries: [AgentEditorSummary]) -> some View {
        let totals = AgentStorageTreemap.scopeTotals(for: summaries)
        let grandTotal = max(1, totals.totalBytes)
        let maxEditorBytes = max(1, summaries.first?.totalBytes ?? 1)
        let shades = AgentScopeStonePalette.shades(for: scheme)

        return PharosCard {
            VStack(alignment: .leading, spacing: PharosSpacing.m) {
                // Overall 3-part stone ribbon
                AgentScopeStoneRibbon(
                    workspaceBytes: totals.workspaceBytes,
                    globalBytes: totals.globalBytes,
                    cacheBytes: totals.cacheBytes,
                    height: 12
                )

                // Scope legend
                HStack(spacing: PharosSpacing.l) {
                    scopeLegendItem(title: l10n.scopeWorkspace, bytes: totals.workspaceBytes, total: grandTotal, color: shades.workspace)
                    scopeLegendItem(title: l10n.scopeGlobal, bytes: totals.globalBytes, total: grandTotal, color: shades.global)
                    scopeLegendItem(title: l10n.scopeVectorCache, bytes: totals.cacheBytes, total: grandTotal, color: shades.cache)
                    Spacer()
                }

                PharosListDivider()

                // Per-editor architectural stone bars (top 6)
                VStack(spacing: PharosSpacing.s + 2) {
                    ForEach(summaries.prefix(6)) { summary in
                        Button {
                            store.selectEditor(summary)
                        } label: {
                            HStack(spacing: PharosSpacing.m) {
                                HStack(spacing: PharosSpacing.s) {
                                    AgentEditorIconView(editor: summary.editor, customAppPath: summary.customAppPath, size: 18)
                                    Text(summary.displayName)
                                        .font(PharosFont.caption.weight(.medium))
                                        .foregroundStyle(PharosColor.textPrimary)
                                        .lineLimit(1)
                                }
                                .frame(width: 128, alignment: .leading)

                                GeometryReader { geo in
                                    let widthRatio = Double(summary.totalBytes) / Double(maxEditorBytes)
                                    AgentScopeStoneRibbon(
                                        workspaceBytes: summary.workspaceBytes,
                                        globalBytes: summary.globalBytes,
                                        cacheBytes: summary.cacheBytes,
                                        height: 8
                                    )
                                    .frame(width: max(8, geo.size.width * widthRatio))
                                }
                                .frame(height: 8)

                                Text(ByteFormat.disk(summary.totalBytes))
                                    .font(PharosFont.captionDigits.weight(.medium))
                                    .foregroundStyle(PharosColor.textSecondary)
                                    .frame(width: 66, alignment: .trailing)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func scopeLegendItem(title: String, bytes: UInt64, total: UInt64, color: Color) -> some View {
        let pct = Int((Double(bytes) / Double(total) * 100).rounded())
        return HStack(spacing: PharosSpacing.xs + 2) {
            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
                .overlay(
                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                        .strokeBorder(PharosColor.separator.opacity(0.5), lineWidth: 0.5)
                )
            Text(title)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textSecondary)
            Text("\(ByteFormat.disk(bytes)) · \(pct)%")
                .font(PharosFont.captionDigits)
                .foregroundStyle(PharosColor.textTertiary)
        }
    }
}

// MARK: - Monochrome Stone Scope Ribbon & Palette

enum AgentScopeStonePalette {
    struct Shades {
        let workspace: Color
        let global: Color
        let cache: Color
    }

    static func shades(for scheme: ColorScheme) -> Shades {
        if scheme == .dark {
            return Shades(
                workspace: Color(white: 0.78),
                global: Color(white: 0.52),
                cache: Color(white: 0.34)
            )
        } else {
            return Shades(
                workspace: Color(white: 0.24),
                global: Color(white: 0.54),
                cache: Color(white: 0.78)
            )
        }
    }
}

struct AgentScopeStoneRibbon: View {
    let workspaceBytes: UInt64
    let globalBytes: UInt64
    let cacheBytes: UInt64
    var height: CGFloat = 6

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let total = Double(max(1, workspaceBytes + globalBytes + cacheBytes))
        let shades = AgentScopeStonePalette.shades(for: scheme)
        let segments: [(UInt64, Color)] = [
            (workspaceBytes, shades.workspace),
            (globalBytes, shades.global),
            (cacheBytes, shades.cache)
        ].filter { $0.0 > 0 }

        GeometryReader { geo in
            HStack(spacing: segments.count > 1 ? 1.5 : 0) {
                ForEach(Array(segments.enumerated()), id: \.offset) { _, seg in
                    let gaps = CGFloat(max(0, segments.count - 1)) * 1.5
                    let width = max(2, (geo.size.width - gaps) * (Double(seg.0) / total))
                    Rectangle()
                        .fill(seg.1)
                        .frame(width: width)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: height)
        .background(PharosColor.fill)
        .clipShape(Capsule(style: .continuous))
    }
}

// MARK: - Quiet Monochrome Capsule Switcher (Matches Dashboard filterPill)

struct AgentCapsuleSwitch<Option: Hashable>: View {
    @Binding var selection: Option
    let options: [(Option, String)]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.0) { value, label in
                let active = selection == value
                Button {
                    if reduceMotion {
                        selection = value
                    } else {
                        withAnimation(.easeOut(duration: 0.14)) {
                            selection = value
                        }
                    }
                } label: {
                    Text(label)
                        .font(.system(size: 11, weight: active ? .semibold : .medium))
                        .foregroundStyle(active ? PharosColor.textPrimary : PharosColor.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background {
                            if active {
                                Capsule(style: .continuous).fill(PharosColor.surface)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2.5)
        .background(Capsule(style: .continuous).fill(PharosColor.fill.opacity(0.7)))
    }
}
