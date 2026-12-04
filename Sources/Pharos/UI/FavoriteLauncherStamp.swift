import AppKit
import SwiftUI

/// Miniature lighthouse postage stamp + wavy maritime postmark affixed to the
/// lower-left cover of `FavoriteLauncherFolder` (256-point folder canvas coordinates).
struct FavoriteFolderStampOverlay: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    var isPreview: Bool = false

    private static let artwork: NSImage? = {
        let bundle = Bundle.main.bundleURL.pathExtension == "app" ? Bundle.main : Bundle.module
        return bundle.url(forResource: "FavoritesLauncherStamp", withExtension: "jpg")
            .flatMap(NSImage.init(contentsOf:))
    }()

    private static let paper = LinearGradient(
        colors: [Color(white: 0.995), Color(white: 0.925)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    private static let ink = Color(red: 0.10, green: 0.22, blue: 0.35)

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let originX = (geometry.size.width - side) / 2
            let originY = (geometry.size.height - side) / 2
            let stampX = originX + side * (74.0 / 256.0)
            let stampY = originY + side * (169.0 / 256.0)
            let postmarkX = originX + side * (115.0 / 256.0)
            let postmarkY = originY + side * (186.0 / 256.0)

            let stampWidth = side * (62.0 / 256.0)
            let stampHeight = side * (77.0 / 256.0)
            let edge = FavoriteStampEdge(
                horizontalHoles: isPreview ? 6 : 4,
                verticalHoles: isPreview ? 8 : 5
            )

            ZStack {
                // 1. Perforated lighthouse stamp adhered to the bottom-left cover of the folder
                edge.fill(Self.paper)
                    .overlay {
                        edge.strokeBorder(.black.opacity(contrast == .increased ? 0.32 : 0.18), lineWidth: 0.55)
                    }
                    .overlay {
                        printedArtwork
                            .frame(width: stampWidth * 0.78, height: stampHeight * 0.80)
                            .clipped()
                    }
                    .frame(width: stampWidth, height: stampHeight)
                    .shadow(
                        color: .black.opacity(scheme == .dark ? 0.26 : 0.22),
                        radius: max(1.0, side * 0.015),
                        x: 0,
                        y: max(0.8, side * 0.011)
                    )
                    .rotationEffect(.degrees(-7.5))
                    .position(x: stampX, y: stampY)

                // 2. Wavy maritime postmark bridging from the stamp's lower-right onto the frosted folder cover
                FavoriteStampPostmark()
                    .stroke(
                        Self.ink.opacity(contrast == .increased ? 0.78 : (scheme == .dark ? 0.54 : 0.56)),
                        style: StrokeStyle(lineWidth: max(0.55, side * 0.0075), lineCap: .round)
                    )
                    .frame(width: side * (74.0 / 256.0), height: side * (44.0 / 256.0))
                    .rotationEffect(.degrees(7))
                    .position(x: postmarkX, y: postmarkY)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var printedArtwork: some View {
        if let artwork = Self.artwork {
            Image(nsImage: artwork)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
        } else {
            PharosColor.fill.overlay {
                Image(systemName: "sun.horizon")
                    .foregroundStyle(PharosColor.textSecondary)
            }
        }
    }
}

private struct FavoriteStampEdge: InsettableShape {
    let horizontalHoles: Int
    let verticalHoles: Int
    private var insetAmount: CGFloat = 0

    init(horizontalHoles: Int = 6, verticalHoles: Int = 8) {
        self.horizontalHoles = horizontalHoles
        self.verticalHoles = verticalHoles
    }

    func path(in bounds: CGRect) -> Path {
        let rect = bounds.insetBy(dx: insetAmount, dy: insetAmount)
        guard rect.width > 0, rect.height > 0 else { return Path() }
        let topLeft = CGPoint(x: rect.minX, y: rect.minY)
        let topRight = CGPoint(x: rect.maxX, y: rect.minY)
        let bottomRight = CGPoint(x: rect.maxX, y: rect.maxY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.maxY)
        var path = Path()
        path.move(to: topLeft)

        func addEdge(from start: CGPoint, to end: CGPoint, holes: Int) {
            let dx = end.x - start.x
            let dy = end.y - start.y
            let length = hypot(dx, dy)
            let spacing = length / CGFloat(holes + 1)
            let radius = spacing * 0.28
            func point(at distance: CGFloat, depth: CGFloat = 0) -> CGPoint {
                CGPoint(x: start.x + (dx * distance - dy * depth) / length,
                        y: start.y + (dy * distance + dx * depth) / length)
            }
            for hole in 1...holes {
                let center = CGFloat(hole) * spacing
                path.addLine(to: point(at: center - radius))
                path.addQuadCurve(to: point(at: center + radius),
                                  control: point(at: center, depth: radius * 1.9))
            }
            path.addLine(to: end)
        }

        addEdge(from: topLeft, to: topRight, holes: horizontalHoles)
        addEdge(from: topRight, to: bottomRight, holes: verticalHoles)
        addEdge(from: bottomRight, to: bottomLeft, holes: horizontalHoles)
        addEdge(from: bottomLeft, to: topLeft, holes: verticalHoles)
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> Self {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

private struct FavoriteStampPostmark: Shape {
    func path(in rect: CGRect) -> Path {
        let ringInset = rect.height * 0.06
        let diameter = rect.height - 2 * ringInset
        let ring = CGRect(x: rect.minX + ringInset, y: rect.minY + ringInset, width: diameter, height: diameter)
        var path = Path(ellipseIn: ring)
        path.addEllipse(in: ring.insetBy(dx: diameter * 0.12, dy: diameter * 0.12))

        let start = ring.maxX + rect.width * 0.025
        let end = rect.maxX - rect.width * 0.02
        let span = end - start
        for offset in [-0.16, 0, 0.16] {
            let y = rect.midY + rect.height * offset
            path.move(to: CGPoint(x: start, y: y))
            path.addCurve(to: CGPoint(x: end, y: y),
                          control1: CGPoint(x: start + span * 0.30, y: y - rect.height * 0.18),
                          control2: CGPoint(x: start + span * 0.65, y: y + rect.height * 0.18))
        }
        return path
    }
}
