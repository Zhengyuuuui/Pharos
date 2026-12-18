import PharosCore
import SwiftUI

struct ProjectMemoryTreemapView: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var selection: Project.ID?
    @ScaledMetric(relativeTo: .caption) private var labelMinimumSide: CGFloat = 18
    @ScaledMetric(relativeTo: .body) private var memoryMinimumHeight: CGFloat = 42
    @ScaledMetric(relativeTo: .body) private var mapHeight: CGFloat = 196

    let projects: [Project]

    var body: some View {
        let ordered = ProjectMemoryTreemap.ordered(projects)
        let selected = ordered.first { $0.id == selection }
        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            HStack(alignment: .firstTextBaseline, spacing: PharosSpacing.s) {
                Label(l10n.memoryByProject, systemImage: "square.split.2x2")
                    .font(PharosFont.sectionTitle)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: PharosSpacing.s)
                if let selected {
                    HStack(spacing: PharosSpacing.s) {
                        Text(selected.name)
                            .foregroundStyle(PharosColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: 168, alignment: .trailing)
                        Text(formatted(selected.memoryBytes))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .fixedSize()
                    }
                    .font(PharosFont.caption)
                    .accessibilityElement(children: .combine)
                }
                if !ordered.isEmpty {
                    projectPicker(ordered)
                }
            }
            .padding(.horizontal, PharosSpacing.xs)

            if ordered.contains(where: { $0.memoryBytes > 0 }) {
                PharosCard(padding: 0) {
                    GeometryReader { geometry in
                        let bounds = CGRect(origin: .zero, size: geometry.size)
                        let tiles = ProjectMemoryTreemap.tiles(for: projects, in: bounds).filter {
                            $0.frame.width >= 1 && $0.frame.height >= 1
                        }
                        let stones = ProjectMemoryStonePalette.stones(count: tiles.count, scheme: scheme)
                        ZStack(alignment: .topLeading) {
                            ForEach(Array(tiles.enumerated()), id: \.element.id) { index, tile in
                                stone(tile, style: stones[index])
                            }
                        }
                        .frame(width: geometry.size.width, height: geometry.size.height)
                    }
                    .frame(height: mapHeight)
                    .clipShape(RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous))
                }
            } else {
                PharosCard {
                    PharosEmptyState(title: l10n.projectMemoryTreemapEmpty, systemImage: "memorychip")
                }
            }
        }
        .onValueChange(of: selected?.id) { id in
            if id == nil { selection = nil }
        }
    }

    private func stone(_ tile: ProjectMemoryTreemap.Tile, style: ProjectMemoryStonePalette.Stone) -> some View {
        let project = tile.project
        let isSelected = selection == tile.id
        let memory = formatted(project.memoryBytes)
        let borderOpacity = contrast == .increased ? 0.48 : 0.22
        let showsLabel = min(tile.frame.width, tile.frame.height) >= labelMinimumSide
        return Button {
            selection = isSelected ? nil : tile.id
        } label: {
            Rectangle()
                .fill(style.fill)
                .overlay(alignment: .topLeading) {
                    if showsLabel {
                        stoneLabel(name: project.name, memory: memory, size: tile.frame.size)
                            .foregroundStyle(style.ink)
                    }
                }
                .overlay {
                    Rectangle().strokeBorder(style.ink.opacity(borderOpacity), lineWidth: 0.5)
                }
                .overlay(alignment: .bottom) {
                    if isSelected {
                        Rectangle()
                            .fill(style.ink.opacity(0.8))
                            .frame(height: min(PharosSpacing.xxs, tile.frame.height))
                    }
                }
                .frame(width: tile.frame.width, height: tile.frame.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(l10n.projectMemoryTreemapReadout(project.name, memory: memory))
        .accessibilityLabel(project.name)
        .accessibilityValue(memory)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .position(x: tile.frame.midX, y: tile.frame.midY)
    }

    @ViewBuilder
    private func stoneLabel(name: String, memory: String, size: CGSize) -> some View {
        let compactName = Text(name)
            .font(PharosFont.caption.weight(.medium))
            .lineLimit(1)
            .fixedSize()
        let initial = Text(String(name.prefix(1)))
            .font(PharosFont.caption.weight(.semibold))
            .fixedSize()

        if #available(macOS 13.0, *) {
            ViewThatFits {
                if size.height >= memoryMinimumHeight {
                    VStack(alignment: .leading, spacing: PharosSpacing.xxs) {
                        ViewThatFits(in: .horizontal) {
                            Text(name)
                                .font(PharosFont.rowLabel)
                                .lineLimit(1)
                                .fixedSize()
                            compactName
                            initial
                        }
                        .frame(width: size.width - 2 * PharosSpacing.s, alignment: .leading)

                        Text(memory)
                            .font(PharosFont.captionDigits)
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
            .accessibilityHidden(true)
        } else {
            Group {
                if size.height >= memoryMinimumHeight {
                    VStack(alignment: .leading, spacing: PharosSpacing.xxs) {
                        Text(name)
                            .font(PharosFont.rowLabel)
                            .lineLimit(1)
                            .frame(maxWidth: max(0, size.width - 2 * PharosSpacing.s), alignment: .leading)

                        Text(memory)
                            .font(PharosFont.captionDigits)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, PharosSpacing.s)
                    .padding(.vertical, PharosSpacing.xs)
                } else if size.width >= 44 {
                    Text(name)
                        .font(PharosFont.caption.weight(.medium))
                        .lineLimit(1)
                        .padding(.horizontal, PharosSpacing.s)
                        .padding(.vertical, PharosSpacing.xxs)
                } else {
                    initial
                        .padding(.horizontal, PharosSpacing.xs)
                        .padding(.vertical, PharosSpacing.xxs)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func projectPicker(_ projects: [Project]) -> some View {
        Menu {
            ForEach(projects) { project in
                Button {
                    selection = project.id
                } label: {
                    let description = l10n.projectMemoryTreemapReadout(project.name, memory: formatted(project.memoryBytes))
                    if project.id == selection {
                        Label(description, systemImage: "checkmark")
                    } else {
                        Text(description)
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize(horizontal: true, vertical: false)
        .help(l10n.projectMemoryTreemapChoose)
        .accessibilityLabel(l10n.projectMemoryTreemapChoose)
    }

    private func formatted(_ bytes: UInt64) -> String {
        bytes.formatted(.byteCount(style: .memory, spellsOutZero: false).locale(l10n.language.locale))
    }
}
