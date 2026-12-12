import SwiftUI
import PharosCore

/// Compact vertical stacked frosted-gray glass folders ("紧凑双列磨砂灰玻璃文件夹叠") for Running Projects.
/// Uses a silver-gray back shell, crisp inner white paper sheet, and translucent frosted-gray glass front flap
/// with zero live backdrop blur, hover dwell intent (scroll-safe), and lazy collapsed rendering.
struct RunningProjectsSlipsView: View {
    @EnvironmentObject private var store: ProjectStore
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let projects: [Project]
    private var externalFilter: Binding<Filter>?
    var onSelect: (Project) -> Void = { _ in }

    enum Filter: Hashable {
        case all
        case exposed
        case pinned
    }

    @State private var internalFilter: Filter = .all
    @State private var query: String = ""
    @State private var hoveredID: String? = nil
    @State private var isInsideDeck: Bool = false
    @State private var pendingHoverTask: Task<Void, Never>? = nil
    @State private var collapseTask: Task<Void, Never>? = nil
    @State private var allowsTwoColumns: Bool = true

    private var filter: Filter {
        get { externalFilter?.wrappedValue ?? internalFilter }
        nonmutating set {
            if let externalFilter {
                externalFilter.wrappedValue = newValue
            } else {
                internalFilter = newValue
            }
        }
    }

    init(
        projects: [Project],
        filter: Binding<Filter>? = nil,
        onSelect: @escaping (Project) -> Void = { _ in }
    ) {
        self.projects = projects
        self.externalFilter = filter
        self.onSelect = onSelect
    }

    private let stackOverlap: CGFloat = 26
    private static let twoColumnThreshold: CGFloat = 580

    private var pinnedProjectIDs: Set<String> {
        var ids: Set<String> = []
        for p in projects where workspaces.favorite(forDirectory: p.directory) != nil {
            ids.insert(p.id)
        }
        return ids
    }

    private func filteredProjects(pinnedIDs: Set<String>) -> [Project] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let normalizedPort = trimmed.hasPrefix(":") ? String(trimmed.dropFirst()) : trimmed

        return projects.filter { project in
            switch filter {
            case .all:
                break
            case .exposed:
                guard project.ports.contains(where: { !$0.loopbackOnly }) else { return false }
            case .pinned:
                guard pinnedIDs.contains(project.id) else { return false }
            }

            guard !trimmed.isEmpty else { return true }
            if project.name.lowercased().contains(trimmed) { return true }
            if project.startCommand.lowercased().contains(trimmed) { return true }
            if let dir = project.directory, dir.lowercased().contains(trimmed) { return true }
            if project.ports.contains(where: { String($0.port).contains(normalizedPort) }) { return true }
            return false
        }
    }

    private func isFolderExpanded(_ project: Project, visibleCount: Int) -> Bool {
        if store.stopping.contains(project.id) || store.stubborn.contains(project.id) {
            return true
        }
        if hoveredID == project.id {
            return true
        }
        let hasQuery = !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        if hasQuery && visibleCount <= 2 && hoveredID == nil {
            return true
        }
        return false
    }

    var body: some View {
        let pinnedIDs = pinnedProjectIDs
        let exposedCount = projects.reduce(0) { $0 + ($1.ports.contains { !$0.loopbackOnly } ? 1 : 0) }
        let visible = filteredProjects(pinnedIDs: pinnedIDs)
        let useTwoColumns = allowsTwoColumns && visible.count >= 4

        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            headerBar(
                visibleCount: visible.count,
                exposedCount: exposedCount,
                pinnedCount: pinnedIDs.count
            )

            if visible.isEmpty {
                PharosCard {
                    PharosEmptyState(
                        title: l10n.folderSearchEmpty,
                        systemImage: "folder",
                        message: query.isEmpty ? l10n.noProjectsDesc : query
                    )
                }
            } else {
                Group {
                    if useTwoColumns {
                        let splitIndex = (visible.count + 1) / 2
                        let leftItems = Array(visible.prefix(splitIndex))
                        let rightItems = Array(visible.dropFirst(splitIndex))

                        HStack(alignment: .top, spacing: PharosSpacing.l) {
                            folderStackColumn(items: leftItems, totalVisibleCount: visible.count, pinnedIDs: pinnedIDs)
                                .frame(maxWidth: .infinity)
                            folderStackColumn(items: rightItems, totalVisibleCount: visible.count, pinnedIDs: pinnedIDs)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        folderStackColumn(items: visible, totalVisibleCount: visible.count, pinnedIDs: pinnedIDs)
                            .frame(maxWidth: 420, alignment: .leading)
                    }
                }
                .padding(.bottom, PharosSpacing.m)
                .onHover { inside in
                    isInsideDeck = inside
                    if inside {
                        collapseTask?.cancel()
                        collapseTask = nil
                    } else {
                        pendingHoverTask?.cancel()
                        pendingHoverTask = nil
                        scheduleCollapse()
                    }
                }
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(
                    key: FolderDeckTwoColumnKey.self,
                    value: geo.size.width >= Self.twoColumnThreshold
                )
            }
        }
        .onPreferenceChange(FolderDeckTwoColumnKey.self) { twoCol in
            if twoCol != allowsTwoColumns {
                allowsTwoColumns = twoCol
            }
        }
        .onChange(of: filter) { _, _ in
            cancelHoverTasks()
            hoveredID = nil
        }
        .onChange(of: query) { _, _ in
            cancelHoverTasks()
            hoveredID = nil
        }
        .onDisappear {
            cancelHoverTasks()
        }
    }

    private func folderStackColumn(items: [Project], totalVisibleCount: Int, pinnedIDs: Set<String>) -> some View {
        VStack(spacing: -stackOverlap) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, project in
                let expanded = isFolderExpanded(project, visibleCount: totalVisibleCount)
                let isLast = index == items.count - 1

                FrostedGlassFolderCard(
                    project: project,
                    isExpanded: expanded,
                    isPinned: pinnedIDs.contains(project.id),
                    isLast: isLast,
                    stackOverlap: stackOverlap,
                    onHoverEnter: {
                        collapseTask?.cancel()
                        collapseTask = nil
                        isInsideDeck = true
                        scheduleHoverFocus(project.id)
                    },
                    onSelect: onSelect
                )
                .zIndex(Double(index) + (expanded ? 0.45 : 0))
            }
        }
    }

    // MARK: - Header with Filter Tabs & Quick Search Capsule

    private func headerBar(visibleCount: Int, exposedCount: Int, pinnedCount: Int) -> some View {
        HStack(alignment: .center, spacing: PharosSpacing.s) {
            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                Image(systemName: "folder")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                    .frame(width: 18)
                Text(l10n.runningProjects)
                    .font(PharosFont.sectionTitle)
                Text("\(visibleCount)")
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textTertiary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(Capsule().fill(PharosColor.fill))
            }

            Spacer(minLength: PharosSpacing.s)

            if exposedCount > 0 || pinnedCount > 0 {
                HStack(spacing: 2) {
                    filterPill(.all, label: l10n.folderFilterAll, dotColor: nil)
                    if exposedCount > 0 {
                        filterPill(.exposed, label: "\(l10n.folderFilterExposed) \(exposedCount)", dotColor: PharosColor.amber)
                    }
                    if pinnedCount > 0 {
                        filterPill(.pinned, label: "\(l10n.folderFilterPinned) \(pinnedCount)", dotColor: nil)
                    }
                }
                .padding(2)
                .background(Capsule().fill(PharosColor.fill.opacity(0.65)))
            }

            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(PharosColor.textTertiary)
                TextField(l10n.folderSearchPlaceholder, text: $query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .frame(width: 132)
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(PharosColor.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(PharosColor.surface)
                    .overlay(Capsule().strokeBorder(PharosColor.separator.opacity(0.35), lineWidth: 0.5))
            )
        }
        .padding(.horizontal, PharosSpacing.xs)
    }

    private func filterPill(_ target: Filter, label: String, dotColor: Color?) -> some View {
        let active = filter == target
        return Button {
            if reduceMotion {
                filter = target
            } else {
                withAnimation(.easeOut(duration: 0.14)) {
                    filter = target
                }
            }
        } label: {
            HStack(spacing: 4) {
                if let dotColor {
                    Circle().fill(dotColor).frame(width: 5, height: 5)
                }
                Text(label)
                    .font(.system(size: 11, weight: active ? .semibold : .medium))
                    .foregroundStyle(active ? PharosColor.textPrimary : PharosColor.textSecondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background {
                if active {
                    Capsule().fill(PharosColor.surface)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Scroll-Safe Hover Dwell & Fluid Spring Transitions

    /// Waits briefly before expanding so wheel/trackpad scrolling or rapid cursor sweeps
    /// never trigger mid-scroll ScrollView height jumps.
    private func scheduleHoverFocus(_ id: String) {
        guard hoveredID != id else {
            pendingHoverTask?.cancel()
            pendingHoverTask = nil
            return
        }
        pendingHoverTask?.cancel()
        let dwellMs = hoveredID == nil ? 90 : 45
        pendingHoverTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(dwellMs))
            guard !Task.isCancelled, isInsideDeck else { return }
            setHovered(id)
        }
    }

    private func setHovered(_ id: String?) {
        guard hoveredID != id else { return }
        if reduceMotion {
            hoveredID = id
        } else {
            withAnimation(.spring(duration: 0.24, bounce: 0.03)) {
                hoveredID = id
            }
        }
    }

    private func scheduleCollapse() {
        collapseTask?.cancel()
        collapseTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled, !isInsideDeck else { return }
            setHovered(nil)
        }
    }

    private func cancelHoverTasks() {
        pendingHoverTask?.cancel()
        pendingHoverTask = nil
        collapseTask?.cancel()
        collapseTask = nil
    }
}

// MARK: - GPU-Light Frosted Gray Translucent Glass Folder

private struct FrostedGlassFolderCard: View {
    @EnvironmentObject private var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let project: Project
    let isExpanded: Bool
    let isPinned: Bool
    let isLast: Bool
    let stackOverlap: CGFloat
    let onHoverEnter: () -> Void
    let onSelect: (Project) -> Void

    @State private var isTabHovered = false

    private static let homePath = FileManager.default.homeDirectoryForCurrentUser.path

    private let foldedHeight: CGFloat = 76
    private let expandedHeight: CGFloat = 148
    private let frontTabHeight: CGFloat = 18
    private let frontTabWidth: CGFloat = 110
    private let cornerRadius: CGFloat = PharosRadius.card

    private var primaryPort: ListeningPort? { project.ports.first }
    private var hasExposedPort: Bool { project.ports.contains { !$0.loopbackOnly } }

    private var shortenedDirectory: String? {
        guard let dir = project.directory else { return nil }
        if dir.hasPrefix(Self.homePath) {
            return "~" + dir.dropFirst(Self.homePath.count)
        }
        return dir
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let totalHeight = isExpanded ? expandedHeight : foldedHeight
        let frontFlapTopOffset: CGFloat = isExpanded ? 52 : 9
        let frontFlapHeight = totalHeight - frontFlapTopOffset

        let backShellShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let paperShape = RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
        let frontFlapShape = GlassFolderFlapShape(
            tabWidth: frontTabWidth,
            tabHeight: frontTabHeight,
            cornerRadius: cornerRadius
        )

        ZStack(alignment: .topLeading) {
            // Layer 1: Silver-gray folder back shell
            backShellShape
                .fill(
                    LinearGradient(
                        colors: [PharosColor.folderBackTop, PharosColor.folderBackBottom],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .overlay {
                    backShellShape.strokeBorder(
                        PharosColor.surface.opacity(isDark ? 0.14 : 0.45),
                        lineWidth: 0.6
                    )
                }
                .padding(.top, isExpanded ? 13 : 3)
                .frame(height: totalHeight, alignment: .bottom)

            // Layer 2: Crisp white paper sheet tucked inside (content built lazily only when expanded)
            ZStack(alignment: .topLeading) {
                paperShape
                    .fill(PharosColor.folderPaper)
                    .overlay {
                        paperShape.strokeBorder(
                            PharosColor.separator.opacity(isDark ? 0.42 : 0.28),
                            lineWidth: 0.6
                        )
                    }

                if isExpanded {
                    VStack(alignment: .leading, spacing: 4.5) {
                        HStack(alignment: .center, spacing: PharosSpacing.s) {
                            Text(project.startCommand)
                                .font(PharosFont.technical)
                                .foregroundStyle(PharosColor.textPrimary.opacity(0.88))
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(project.startCommand)

                            Spacer(minLength: PharosSpacing.xs)

                            if project.ports.count > 1 {
                                PortChips(ports: Array(project.ports.dropFirst()))
                            } else if project.processCount > 1 {
                                Text(l10n.folderProcesses(project.processCount))
                                    .font(.system(size: 10).monospacedDigit())
                                    .foregroundStyle(PharosColor.textTertiary)
                            }
                        }

                        if let dir = shortenedDirectory {
                            HStack(spacing: 4) {
                                Image(systemName: "folder")
                                    .font(.system(size: 9.5))
                                Text(dir)
                                    .font(.system(size: 10.5))
                                    .lineLimit(1)
                                    .truncationMode(.head)
                            }
                            .foregroundStyle(PharosColor.textSecondary)
                            .help(project.directory ?? dir)
                        }
                    }
                    .padding(.horizontal, PharosSpacing.m)
                    .padding(.top, 8)
                    .transition(.opacity.combined(with: .offset(y: 6)))
                }
            }
            .clipShape(paperShape)
            .padding(.horizontal, 9)
            .frame(height: max(38, totalHeight - 10), alignment: .top)
            .offset(y: isExpanded ? 0 : 1)

            // Layer 3: Frosted translucent silver-gray outer glass shell (zero live blur)
            ZStack(alignment: .topLeading) {
                frontFlapShape
                    .fill(
                        LinearGradient(
                            colors: [
                                PharosColor.folderGlassTop.opacity(reduceTransparency ? 1.0 : (isDark ? 0.78 : 0.74)),
                                PharosColor.folderGlassBottom.opacity(reduceTransparency ? 1.0 : (isDark ? 0.88 : 0.84))
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .overlay {
                        if !reduceTransparency {
                            frontFlapShape.fill(
                                EllipticalGradient(
                                    colors: [
                                        Color.white.opacity(isDark ? (isExpanded ? 0.14 : 0.08) : (isExpanded ? 0.42 : 0.30)),
                                        .clear
                                    ],
                                    center: UnitPoint(x: 0.25, y: 0.28),
                                    endRadiusFraction: 0.52
                                )
                            )
                        }
                    }
                    .overlay {
                        frontFlapShape.stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(isDark ? (isExpanded ? 0.38 : 0.24) : (isExpanded ? 0.96 : 0.88)),
                                    Color.white.opacity(isDark ? 0.14 : 0.62),
                                    (isExpanded && hasExposedPort)
                                        ? PharosColor.amber.opacity(0.60)
                                        : PharosColor.separator.opacity(isDark || contrast == .increased ? 0.58 : 0.36),
                                    Color.white.opacity(isDark ? 0.20 : 0.78)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: isExpanded ? 1.15 : 0.95
                        )
                    }
                    .shadow(
                        color: Color.black.opacity(isExpanded ? (isDark ? 0.30 : 0.09) : 0.0),
                        radius: 4,
                        x: 0,
                        y: 2
                    )

                // Front Glass Shell Content
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 0) {
                        tabContent
                            .frame(width: frontTabWidth - 14, height: frontTabHeight, alignment: .leading)
                            .padding(.leading, 11)
                        Spacer(minLength: 0)
                    }

                    Button {
                        onSelect(project)
                    } label: {
                        HStack(alignment: .center, spacing: PharosSpacing.s) {
                            Text(project.name)
                                .font(.system(size: 13.5, weight: isExpanded ? .semibold : .medium))
                                .foregroundStyle(PharosColor.textPrimary)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            if isPinned {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(PharosColor.amber.opacity(0.9))
                            }

                            Spacer(minLength: PharosSpacing.s)

                            Text(ByteFormat.short(project.memoryBytes))
                                .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                                .foregroundStyle(PharosColor.textPrimary.opacity(isExpanded ? 1.0 : 0.82))
                        }
                        .padding(.horizontal, PharosSpacing.m + 1)
                        .frame(height: 26)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if isExpanded {
                        HStack(alignment: .center, spacing: PharosSpacing.xs + 2) {
                            Button {
                                onSelect(project)
                            } label: {
                                HStack(spacing: 3) {
                                    Text(l10n.folderOpenDetails)
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 8.5, weight: .semibold))
                                }
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(PharosColor.textPrimary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3.5)
                                .background(Capsule().fill(PharosColor.surface.opacity(isDark ? 0.25 : 0.65)))
                            }
                            .buttonStyle(.plain)

                            Spacer(minLength: PharosSpacing.xs)

                            PinButton(project: project)
                            StopButton(project: project, compact: true)
                        }
                        .padding(.horizontal, PharosSpacing.m + 1)
                        .padding(.top, 9)
                        .transition(.opacity.combined(with: .offset(y: 4)))
                    }
                }
                .clipped()
            }
            .frame(height: frontFlapHeight, alignment: .top)
            .offset(y: frontFlapTopOffset)
        }
        .frame(height: totalHeight, alignment: .top)
        .padding(.bottom, (isExpanded && !isLast) ? (stackOverlap + 8) : 0)
        .contentShape(Rectangle())
        .onHover { hovering in
            if hovering {
                onHoverEnter()
            }
        }
    }

    @ViewBuilder
    private var tabContent: some View {
        if let port = primaryPort {
            Button {
                store.openInBrowser(port)
            } label: {
                HStack(spacing: 4.5) {
                    Circle()
                        .fill(hasExposedPort ? PharosColor.amber : PharosColor.success)
                        .frame(width: 5.5, height: 5.5)

                    Text(":\(String(port.port))")
                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(isTabHovered ? PharosColor.accent : PharosColor.textPrimary)

                    if !port.loopbackOnly {
                        Image(systemName: "globe")
                            .font(.system(size: 8.5, weight: .medium))
                            .foregroundStyle(PharosColor.amber)
                    }

                    if project.ports.count > 1 {
                        Text("+\(project.ports.count - 1)")
                            .font(.system(size: 9.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(PharosColor.textSecondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isTabHovered = $0 }
            .help("\(l10n.openInBrowser) — \(port.loopbackOnly ? l10n.localOnlyHelp : l10n.allInterfacesHelp)")
            .contextMenu {
                Button {
                    store.openInBrowser(port)
                } label: {
                    Label(l10n.openInBrowser, systemImage: "safari")
                }

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("http://localhost:\(port.port)", forType: .string)
                } label: {
                    Label(l10n.copyURL, systemImage: "link")
                }

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("\(port.port)", forType: .string)
                } label: {
                    Label(l10n.copyPortNumber, systemImage: "number")
                }

                Divider()

                Button(role: .destructive) {
                    store.terminatePort(port)
                } label: {
                    Label(l10n.closePortAction(port.port), systemImage: "xmark.circle")
                }
            }
        } else {
            HStack(spacing: 4.5) {
                Circle()
                    .fill(PharosColor.success)
                    .frame(width: 5.5, height: 5.5)
                Text("PID \(project.allPIDs.first ?? 0)")
                    .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(PharosColor.textSecondary)
            }
        }
    }
}

// MARK: - Glass Folder Front Flap Shape

private struct GlassFolderFlapShape: Shape {
    let tabWidth: CGFloat
    let tabHeight: CGFloat
    let cornerRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        let r = min(cornerRadius, max(4, (h - tabHeight) * 0.45), w * 0.25)
        let tabR: CGFloat = min(9.0, tabHeight * 0.45)
        let clampedTabW = min(max(tabWidth, tabR * 2 + 24), w - r - 24)
        let sStart = clampedTabW - 14
        let sEnd = clampedTabW + 10

        var path = Path()
        path.move(to: CGPoint(x: 0, y: tabR))
        path.addQuadCurve(to: CGPoint(x: tabR, y: 0), control: CGPoint(x: 0, y: 0))
        path.addLine(to: CGPoint(x: sStart, y: 0))
        path.addCurve(
            to: CGPoint(x: sEnd, y: tabHeight),
            control1: CGPoint(x: sStart + 12, y: 0),
            control2: CGPoint(x: sEnd - 12, y: tabHeight)
        )
        path.addLine(to: CGPoint(x: w - r, y: tabHeight))
        path.addQuadCurve(to: CGPoint(x: w, y: tabHeight + r), control: CGPoint(x: w, y: tabHeight))
        path.addLine(to: CGPoint(x: w, y: h - r))
        path.addQuadCurve(to: CGPoint(x: w - r, y: h), control: CGPoint(x: w, y: h))
        path.addLine(to: CGPoint(x: r, y: h))
        path.addQuadCurve(to: CGPoint(x: 0, y: h - r), control: CGPoint(x: 0, y: h))
        path.addLine(to: CGPoint(x: 0, y: tabR))
        path.closeSubpath()
        return path
    }
}

private struct FolderDeckTwoColumnKey: PreferenceKey {
    static var defaultValue: Bool = true
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue()
    }
}
