import AppKit
import PharosCore
import SwiftUI

struct PortDistributionView: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var selection: PortDistributionProfile.Point.ID?
    @State private var hovering: PortDistributionProfile.Point.ID?
    @ScaledMetric(relativeTo: .caption) private var axisInset: CGFloat = 22
    @ScaledMetric(relativeTo: .body) private var plotHeight: CGFloat = 138

    let projects: [Project]
    var onSelectProject: (Project) -> Void

    var body: some View {
        let profile = PortDistributionProfile(projects: projects)
        if profile.points.isEmpty {
            PharosEmptyState(title: l10n.portMapEmpty, systemImage: "network.slash")
                .onAppear { selection = nil }
        } else {
            let selectedID = profile.points.first { $0.id == selection }?.id
            GeometryReader { proxy in
                let plot = plotRect(in: CGSize(width: proxy.size.width, height: plotHeight))
                let layout = profile.layout(width: plot.width, height: plot.height)
                VStack(spacing: PharosSpacing.s) {
                    ridge(layout, plot: plot)
                        .frame(height: plotHeight)
                    axis(layout, plot: plot)
                }
            }
            .frame(height: plotHeight + PharosSpacing.s + axisInset)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(l10n.portMapAxis)
            .onChange(of: selectedID) { _, id in
                if id == nil { selection = nil }
            }
        }
    }

    private func ridge(_ layout: PortDistributionProfile.Layout, plot: CGRect) -> some View {
        let groups = layout.groups(within: PharosSpacing.l / max(1, plot.width))
        let selectedGroup = groups.first { $0.points.contains { $0.id == selection } }
        let focused = layout.points.first { $0.id == (selection ?? hovering) }
        return ZStack(alignment: .topLeading) {
            ridgeShape(layout, plot: plot)
                .accessibilityHidden(true)

            ForEach(groups.indices, id: \.self) { index in
                portTarget(groups, index: index, plot: plot)
            }

            if let focused {
                Circle()
                    .fill(PharosColor.textPrimary)
                    .overlay(Circle().strokeBorder(PharosColor.surface, lineWidth: 1))
                    .frame(width: PharosSpacing.s, height: PharosSpacing.s)
                    .position(coordinate(focused, in: plot))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            Color.clear
                .frame(width: 1, height: 1)
                .popover(
                    isPresented: Binding(
                        get: { selectedGroup != nil },
                        set: { if !$0 { selection = nil } }
                    ),
                    arrowEdge: .bottom
                ) {
                    if let selectedGroup {
                        PortPointDetails(group: selectedGroup, selection: $selection) { id in
                            selection = nil
                            if let project = projects.first(where: { $0.id == id }) {
                                onSelectProject(project)
                            }
                        }
                    }
                }
                .position(selectedGroup.map { coordinate($0.anchor, in: plot) } ?? .zero)
                .accessibilityHidden(true)
        }
    }

    private func portTarget(
        _ groups: [PortDistributionProfile.Group], index: Int, plot: CGRect
    ) -> some View {
        let group = groups[index]
        let first = plot.minX + plot.width * group.points[0].position
        let last = plot.minX + plot.width * (group.points.last?.position ?? group.anchor.position)
        let previous = index > 0 ? groups[index - 1].points.last : nil
        let next = index + 1 < groups.count ? groups[index + 1].points.first : nil
        let lowerLimit = previous.map { (first + coordinate($0, in: plot).x) / 2 } ?? 0
        let upperLimit = next.map { (last + coordinate($0, in: plot).x) / 2 } ?? (plot.maxX + axisInset)
        let left = max(lowerLimit, first - PharosSpacing.l)
        let right = min(upperLimit, last + PharosSpacing.l)
        let active = group.points.contains { $0.id == selection }
        let targetHeight = plot.maxY + PharosSpacing.xs

        return Button {
            let target = group.points.first { $0.id == hovering } ?? group.anchor
            selection = selection == target.id ? nil : target.id
        } label: {
            Rectangle()
                .fill(Color.clear)
                .frame(width: max(0, right - left), height: targetHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                let cursorX = left + location.x
                hovering = group.points.min { lhs, rhs in
                    let a = coordinate(lhs, in: plot)
                    let b = coordinate(rhs, in: plot)
                    return hypot(a.x - cursorX, a.y - location.y) < hypot(b.x - cursorX, b.y - location.y)
                }?.id
            case .ended:
                if group.points.contains(where: { $0.id == hovering }) { hovering = nil }
            }
        }
        .accessibilityLabel(
            group.points.count == 1
                ? l10n.portMapPoint(group.anchor.port.port, project: group.anchor.projectName)
                : l10n.portMapGroup(group.anchor.port.port, count: group.points.count)
        )
        .accessibilityAddTraits(active ? .isSelected : [])
        .position(x: (left + right) / 2, y: targetHeight / 2)
    }

    private func coordinate(_ point: PortDistributionProfile.Point, in plot: CGRect) -> CGPoint {
        coordinate(position: point.position, height: point.height, in: plot)
    }

    private func coordinate(position: Double, height: Double, in plot: CGRect) -> CGPoint {
        CGPoint(x: plot.minX + plot.width * position, y: plot.maxY - plot.height * height)
    }

    private func ridgeShape(_ layout: PortDistributionProfile.Layout, plot: CGRect) -> some View {
        Canvas { context, _ in
            let coordinates = layout.ridge.map {
                coordinate(position: $0.position, height: $0.height, in: plot)
            }
            guard let first = coordinates.first else { return }
            let slopes = coordinates.indices.map { index -> CGFloat in
                guard index > 0, index < coordinates.count - 1 else { return 0 }
                let before = coordinates[index - 1]
                let point = coordinates[index]
                let after = coordinates[index + 1]
                guard point.x > before.x, after.x > point.x else { return 0 }
                let incoming = (point.y - before.y) / (point.x - before.x)
                let outgoing = (after.y - point.y) / (after.x - point.x)
                guard incoming * outgoing > 0 else { return 0 }
                return incoming > 0 ? min(incoming, outgoing) : max(incoming, outgoing)
            }
            let outline = Path { path in
                path.move(to: first)
                for index in coordinates.indices.dropLast() {
                    let start = coordinates[index]
                    let end = coordinates[index + 1]
                    let step = (end.x - start.x) / 3
                    if step == 0 {
                        path.addLine(to: end)
                    } else {
                        path.addCurve(to: end,
                                      control1: CGPoint(x: start.x + step, y: start.y + step * slopes[index]),
                                      control2: CGPoint(x: end.x - step, y: end.y - step * slopes[index + 1]))
                    }
                }
            }
            var fill = outline
            fill.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
            fill.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
            fill.closeSubpath()

            let tint = PharosColor.textSecondary
            context.fill(fill, with: .linearGradient(
                Gradient(colors: [tint.opacity(scheme == .dark ? 0.64 : 0.42), tint.opacity(0.15)]),
                startPoint: CGPoint(x: 0, y: plot.minY), endPoint: CGPoint(x: 0, y: plot.maxY)
            ))
            context.stroke(outline, with: .color(tint.opacity(contrast == .increased ? 0.9 : 0.56)),
                           style: StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round))

            let marks = Path { path in
                for point in layout.points {
                    let center = coordinate(point, in: plot)
                    path.addEllipse(in: CGRect(x: center.x - 1.5, y: center.y - 1.5, width: 3, height: 3))
                }
            }
            context.fill(marks, with: .color(tint.opacity(contrast == .increased ? 0.9 : 0.56)))
        }
        .allowsHitTesting(false)
    }

    private func plotRect(in size: CGSize) -> CGRect {
        let inset = min(axisInset, size.width / 2)
        let top = size.height * 0.32
        let bottom = max(top, size.height - PharosSpacing.xs)
        return CGRect(x: inset, y: top, width: size.width - 2 * inset, height: bottom - top)
    }

    private func axis(_ layout: PortDistributionProfile.Layout, plot: CGRect) -> some View {
        let range = PortDistributionProfile.portRange
        let middle = layout.axisPosition(at: PortDistributionProfile.position(of: 10000))
        let endpointClearance = min(middle, 1 - middle) * plot.width
        let ticks = endpointClearance < 2 * axisInset
            ? [range.lowerBound, range.upperBound]
            : [range.lowerBound, 10000, range.upperBound]
        return ZStack(alignment: .topLeading) {
            ForEach(ticks, id: \.self) { port in
                let position = layout.axisPosition(at: PortDistributionProfile.position(of: port))
                Text(verbatim: String(port))
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
                    .fixedSize()
                    .position(x: plot.minX + plot.width * position, y: axisInset / 2)
            }
        }
        .frame(height: axisInset)
        .accessibilityHidden(true)
    }
}

private struct PortPointDetails: View {
    @ObservedObject private var l10n = L10n.shared
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 20
    @ScaledMetric(relativeTo: .caption) private var summaryHeight: CGFloat = 16
    let group: PortDistributionProfile.Group
    @Binding var selection: PortDistributionProfile.Point.ID?
    let onSelectProject: (Project.ID) -> Void

    var body: some View {
        let projects = projectGroups
        let needsScroll = projects.count > 6 || projects.contains { $0.count > 3 }
        let lines = projects.reduce(0) { $0 + ($1.count <= 3 ? 1 : 1 + ($1.count + 3) / 4) }
        let rowsHeight = min(168, CGFloat(lines) * rowHeight + CGFloat(projects.count - 1) * PharosSpacing.s)

        return VStack(alignment: .leading, spacing: PharosSpacing.s) {
            Group {
                if needsScroll {
                    ScrollView { rows(projects) }
                } else {
                    rows(projects)
                }
            }
            .frame(height: rowsHeight, alignment: .topLeading)
            if let point = group.points.first(where: { $0.id == selection }) {
                let bytes = point.memoryBytes?.formatted(
                    .byteCount(style: .memory, spellsOutZero: false).locale(l10n.language.locale)
                )
                Text(l10n.portMapPointSummary(bytes, count: point.projectPortCount))
                    .font(PharosFont.caption)
                    .foregroundStyle(PharosColor.textSecondary)
                    .frame(height: summaryHeight)
            }
        }
        .frame(maxWidth: 300, alignment: .leading)
        .padding(PharosSpacing.m)
        .frame(height: rowsHeight + PharosSpacing.s + summaryHeight + 2 * PharosSpacing.m, alignment: .topLeading)
    }

    private var projectGroups: [[PortDistributionProfile.Point]] {
        let projects = Dictionary(grouping: group.points, by: \.id.projectID)
        var seen: Set<Project.ID> = []
        return group.points.compactMap { point in
            seen.insert(point.id.projectID).inserted ? projects[point.id.projectID] : nil
        }
    }

    private func rows(_ projects: [[PortDistributionProfile.Point]]) -> some View {
        VStack(alignment: .leading, spacing: PharosSpacing.s) {
            ForEach(projects.indices, id: \.self) { index in
                let points = projects[index]
                if let first = points.first {
                    Group {
                        if points.count <= 3 {
                            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.m) {
                                HStack(spacing: PharosSpacing.s) { portNumbers(points) }
                                    .fixedSize()
                                projectName(first)
                            }
                            .frame(height: rowHeight)
                        } else {
                            VStack(alignment: .leading, spacing: PharosSpacing.xs) {
                                FlowLayout(spacing: PharosSpacing.s) { portNumbers(points) }
                                projectName(first)
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func portNumbers(_ points: [PortDistributionProfile.Point]) -> some View {
        ForEach(points) { point in
            let port = point.port
            let scope = port.loopbackOnly ? l10n.portMapLocalOnly : l10n.portMapNonLoopback
            Button {
                selection = point.id
            } label: {
                HStack(spacing: PharosSpacing.xs) {
                    if !port.loopbackOnly {
                        Image(systemName: "diamond.fill")
                            .font(.caption2)
                            .imageScale(.small)
                            .foregroundStyle(PharosColor.warning)
                            .accessibilityHidden(true)
                    }
                    Text(verbatim: String(port.port))
                        .font(PharosFont.body.monospacedDigit().weight(.medium))
                        .underline(selection == point.id)
                }
                .fixedSize()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(port.loopbackOnly ? scope : l10n.portMapNonLoopbackHelp)
            .accessibilityLabel(l10n.portMapPoint(port.port, project: point.projectName))
            .accessibilityValue(scope)
            .accessibilityAddTraits(selection == point.id ? .isSelected : [])
            .contextMenu {
                Button(l10n.copyPortNumber) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(String(port.port), forType: .string)
                }
            }
        }
    }

    private func projectName(_ point: PortDistributionProfile.Point) -> some View {
        Button {
            onSelectProject(point.id.projectID)
        } label: {
            Text(point.projectName)
                .font(PharosFont.caption)
                .foregroundStyle(PharosColor.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .buttonStyle(.plain)
        .help(point.projectName)
        .accessibilityHint(l10n.portMapViewProject)
    }
}
