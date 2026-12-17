import AppKit
import SwiftUI
import PharosCore

struct FavoritesLauncherView: View {
    @EnvironmentObject private var store: ProjectStore
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var selectedID: Favorite.ID?
    let onSelect: (Favorite) -> Void

    var body: some View {
        let statuses = workspaces.statuses(store.projects)
        VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
            PharosSectionHeader(title: l10n.favorites, systemImage: "star") {
                PharosActionButton(l10n.addWorkspace, systemImage: "plus") {
                    if let id = workspaces.addFolder(), let favorite = workspaces.favorite(id: id) {
                        selectedID = id
                        onSelect(favorite)
                    }
                }
                .controlSize(.small)
            }
            .padding(.horizontal, PharosSpacing.xs)

            WorkspaceErrorBanner()

            if let selected = statuses.first(where: { $0.favorite.id == selectedID }) ?? statuses.first {
                FavoriteLauncherPreview(status: selected, onSelect: onSelect)
                    .id(selected.favorite.id)
                folderStrip(statuses, selectedID: selected.favorite.id)
            } else {
                PharosCard {
                    Text(l10n.favoritesEmpty)
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, PharosSpacing.s)
                }
            }
        }
    }

    private func folderStrip(_ statuses: [FavoriteStatus], selectedID: Favorite.ID) -> some View {
        GeometryReader { geometry in
            ScrollView(.horizontal) {
                LazyHStack(spacing: PharosSpacing.m) {
                    ForEach(statuses, id: \.favorite.id) { status in
                        let isSelected = status.favorite.id == selectedID
                        Button {
                            self.selectedID = status.favorite.id
                        } label: {
                            VStack(spacing: PharosSpacing.xs) {
                                FavoriteLauncherFolder()
                                    .frame(width: 76, height: 76)
                                    .overlay(alignment: .bottomTrailing) {
                                        if status.isRunning {
                                            Circle()
                                                .fill(PharosColor.success)
                                                .frame(width: 10, height: 10)
                                                .overlay(Circle().strokeBorder(PharosColor.surface, lineWidth: 1.5))
                                                .padding(PharosSpacing.s)
                                        }
                                    }
                                    .offset(y: isSelected ? -PharosSpacing.xxs : 0)
                                Text(status.favorite.name)
                                    .font(PharosFont.caption.weight(isSelected ? .semibold : .regular))
                                    .foregroundStyle(isSelected ? PharosColor.textPrimary : PharosColor.textSecondary)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Capsule()
                                    .fill(isSelected ? PharosColor.textPrimary : Color.clear)
                                    .frame(width: PharosSpacing.m, height: PharosSpacing.xxs)
                            }
                            .frame(width: 114)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(status.favorite.name)
                        .accessibilityLabel(status.favorite.name)
                        .accessibilityValue(status.isRunning ? l10n.runningNow : l10n.notRunning)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, PharosSpacing.xs)
                .frame(minWidth: geometry.size.width, minHeight: geometry.size.height)
                .pharosSlimScroller(.horizontal)
            }
            .pharosVisibleHorizontalScrollIndicators()
        }
        .frame(height: 112)
    }
}

private struct FavoriteLauncherPreview: View {
    @ObservedObject private var workspaces = WorkspaceStore.shared
    @ObservedObject private var l10n = L10n.shared
    @State private var showingPorts = false
    @State private var showingCommandEditor = false
    @State private var draftCommand = ""
    @FocusState private var commandFocused: Bool

    let status: FavoriteStatus
    let onSelect: (Favorite) -> Void

    var body: some View {
        let favorite = status.favorite
        let ports = status.ports
        let shape = RoundedRectangle(cornerRadius: PharosRadius.container, style: .continuous)
        HStack(spacing: PharosSpacing.l) {
            VStack(alignment: .leading, spacing: PharosSpacing.s) {
                Text(favorite.name)
                    .font(PharosFont.pageTitle)
                    .lineLimit(2)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: PharosSpacing.s) {
                    RunDot(running: status.isRunning)
                        .accessibilityHidden(true)
                    Text(summary(ports: ports))
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textSecondary)
                }
                HStack(spacing: PharosSpacing.xs) {
                    primaryAction(favorite, ports: ports)
                    Button(l10n.favoriteLauncherDetails) { onSelect(favorite) }
                        .buttonStyle(FavoriteLauncherButtonStyle(primary: false))
                }
                .padding(.top, PharosSpacing.xs)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            FavoriteLauncherFolder(isPreview: true)
                .frame(width: 128, height: 128)
                .frame(width: 196)
        }
        .padding(.horizontal, PharosSpacing.xl)
        .padding(.vertical, PharosSpacing.m)
        .background {
            shape.fill(PharosColor.surfaceSecondary)
                .overlay {
                    shape.fill(EllipticalGradient(colors: [PharosColor.favoritePreviewGlow, .clear],
                                                  center: UnitPoint(x: 0.86, y: 0.44), endRadiusFraction: 0.67))
                }
                .overlay { shape.strokeBorder(PharosColor.separator.opacity(0.32), lineWidth: 1) }
        }
    }

    private func summary(ports: [ListeningPort]) -> String {
        if status.isRunning {
            let visiblePorts = ports.prefix(2).map { ":\($0.port)" }.joined(separator: " ")
            let portSummary = ports.count > 2 ? "\(visiblePorts) +\(ports.count - 2)" : visiblePorts
            return l10n.favoriteLauncherRunning(ports: portSummary, memory: ByteFormat.short(status.memoryBytes))
        }
        return status.favorite.command.isEmpty ? l10n.favoriteLauncherNoCommand : l10n.notRunning
    }

    @ViewBuilder
    private func primaryAction(_ favorite: Favorite, ports: [ListeningPort]) -> some View {
        if status.isRunning {
            if !ports.isEmpty {
                Button(l10n.favoriteLauncherViewPorts) { showingPorts = true }
                    .buttonStyle(FavoriteLauncherButtonStyle())
                    .popover(isPresented: $showingPorts, arrowEdge: .bottom) {
                        VStack(alignment: .leading, spacing: PharosSpacing.s) {
                            Text(l10n.ports).font(PharosFont.sectionTitle)
                            if #available(macOS 13.0, *) {
                                ViewThatFits(in: .vertical) {
                                    PortChips(ports: ports, large: true).fixedSize(horizontal: false, vertical: true)
                                    ScrollView { PortChips(ports: ports, large: true) }
                                }
                                .frame(maxHeight: 168)
                            } else {
                                ScrollView { PortChips(ports: ports, large: true) }
                                    .frame(maxHeight: 168)
                            }
                        }
                        .frame(width: 240, alignment: .leading)
                        .padding(PharosSpacing.l)
                    }
            }
        } else if favorite.command.isEmpty {
            Button(l10n.favoriteLauncherSetCommand) {
                draftCommand = favorite.command
                showingCommandEditor = true
            }
            .buttonStyle(FavoriteLauncherButtonStyle())
            .popover(isPresented: $showingCommandEditor, arrowEdge: .bottom) {
                VStack(alignment: .leading, spacing: PharosSpacing.m) {
                    Text(l10n.favoriteLauncherSetCommand).font(PharosFont.sectionTitle)
                    TextField(l10n.commandPlaceholder, text: $draftCommand)
                        .textFieldStyle(.roundedBorder)
                        .font(PharosFont.technical)
                        .focused($commandFocused)
                        .onSubmit(saveCommand)
                    HStack(spacing: PharosSpacing.s) {
                        PharosActionButton(l10n.save, role: .primary, action: saveCommand)
                            .disabled(draftCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        PharosActionButton(l10n.cancel) { showingCommandEditor = false }
                    }
                    .controlSize(.small)
                }
                .frame(width: 272, alignment: .leading)
                .padding(PharosSpacing.l)
                .pharosDefaultFocus($commandFocused, true)
            }
        } else {
            Button(l10n.openInTerminal) { workspaces.openInTerminal(favorite) }
                .buttonStyle(FavoriteLauncherButtonStyle())
        }
    }

    private func saveCommand() {
        let command = draftCommand.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !command.isEmpty else { return }
        workspaces.update(id: status.favorite.id, command: command)
        showingCommandEditor = false
    }
}

private struct FavoriteLauncherFolder: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private static let artwork = loadArtwork("FavoritesLauncherFolder")
    private static let lightArtwork = loadArtwork("FavoritesLauncherFolderLight")
    var isPreview = false

    private static func loadArtwork(_ name: String) -> NSImage? {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        return bundle.url(forResource: name, withExtension: "png")
            .flatMap(NSImage.init(contentsOf:))
    }

    var body: some View {
        let lightArtwork = colorScheme == .light ? Self.lightArtwork : nil
        Group {
            if let artwork = lightArtwork ?? Self.artwork {
                Group {
                    if lightArtwork != nil && !reduceTransparency {
                        FavoriteFolderGlass(artwork: artwork, isPreview: isPreview)
                    } else {
                        Image(nsImage: artwork).resizable().interpolation(.high).scaledToFit()
                    }
                }
                .overlay {
                    FavoriteFolderStampOverlay(isPreview: isPreview)
                }
            } else {
                Image(systemName: "folder.fill").resizable().scaledToFit()
                    .foregroundStyle(PharosColor.textSecondary)
                    .padding(PharosSpacing.m)
            }
        }
        .accessibilityHidden(true)
    }
}

private struct FavoriteFolderGlass: View {
    let artwork: NSImage
    let isPreview: Bool
    private let face = FavoriteFolderGlassFace()

    var body: some View {
        let image = Image(nsImage: artwork).resizable().interpolation(.high).scaledToFit()

        image
            .mask {
                Rectangle()
                    .overlay { face.opacity(0.68).blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .background {
                if isPreview { previewMaterial }
            }
            .overlay {
                image.scaleEffect(x: 1, y: 1.27, anchor: .top)
                    .blur(radius: 0.5)
                    .mask {
                        face.fill(LinearGradient(stops: [
                            .init(color: .white, location: 0.35),
                            .init(color: .clear, location: 0.56)
                        ], startPoint: .top, endPoint: .bottom))
                    }
                    .opacity(0.35)
            }
            .overlay {
                face.fill(EllipticalGradient(colors: [PharosColor.surface.opacity(0.58), .clear],
                                             center: UnitPoint(x: 0.28, y: 0.39), endRadiusFraction: 0.35))
                    .overlay {
                        face.stroke(LinearGradient(colors: [
                            PharosColor.surface.opacity(0.96),
                            PharosColor.surface.opacity(0.75),
                            PharosColor.separator.opacity(0.55),
                            PharosColor.surface.opacity(0.86)
                        ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.75)
                    }
            }
    }

    @ViewBuilder
    private var previewMaterial: some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            Color.clear.glassEffect(.clear, in: face)
        } else {
            compatibleMaterial
        }
        #else
        compatibleMaterial
        #endif
    }

    private var compatibleMaterial: some View {
        face.fill(.ultraThinMaterial).opacity(0.32)
    }
}

private struct FavoriteFolderGlassFace: Shape {
    func path(in rect: CGRect) -> Path {
        // The front panel follows the silver artwork's 256-point canvas.
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width / 256, y: rect.minY + y * rect.height / 256)
        }

        var path = Path()
        path.move(to: point(28, 107))
        path.addQuadCurve(to: point(38, 96), control: point(28, 97))
        path.addQuadCurve(to: point(56, 83), control: point(44, 96))
        path.addLine(to: point(105, 83))
        path.addQuadCurve(to: point(117, 90), control: point(115, 83))
        path.addQuadCurve(to: point(129, 97), control: point(122, 97))
        path.addLine(to: point(215, 97))
        path.addQuadCurve(to: point(227, 109), control: point(227, 97))
        path.addLine(to: point(227, 202))
        path.addQuadCurve(to: point(215, 215), control: point(227, 215))
        path.addLine(to: point(40, 215))
        path.addQuadCurve(to: point(28, 202), control: point(28, 215))
        path.closeSubpath()
        return path
    }
}

private struct FavoriteLauncherButtonStyle: ButtonStyle {
    var primary = true
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: PharosRadius.control, style: .continuous)
        let background: Color = if configuration.isPressed {
            PharosColor.fillPressed
        } else if hovering {
            PharosColor.fillHover
        } else {
            primary ? PharosColor.fill : .clear
        }
        configuration.label
            .font(PharosFont.caption.weight(primary ? .semibold : .medium))
            .foregroundStyle(primary ? PharosColor.textPrimary : PharosColor.textSecondary)
            .padding(.horizontal, PharosSpacing.m)
            .padding(.vertical, PharosSpacing.s)
            .background(shape.fill(background))
            .contentShape(shape)
            .onHover { hovering = $0 }
    }
}
