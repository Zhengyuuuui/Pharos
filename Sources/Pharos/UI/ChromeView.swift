import AppKit
import SwiftUI
import PharosCore

/// Main window page: Upstream Clash/Mihomo harbor console + Stacked Maritime Ferry Ticket Deck.
/// Each browser instance is rendered as a horizontal boarding pass with a serrated top perforation
/// edge, layered directly over the next ticket (echoing Dashboard's stacked slips) in a calm
/// pale maritime blue & charcoal-slate palette.
struct BrowserNetworkView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var router = WindowRouter.shared
    @State private var editingPresetId: String?
    /// nil = all browsers.
    @State private var filter: ChromiumBrowser?

    var body: some View {
        let browsers = chrome.browsersInUse(store.chrome)
        let activeFilter = filter.flatMap { browsers.contains($0) ? $0 : nil }
        let entries = chrome.entries(store.chrome, browser: activeFilter)
        let running = entries.compactMap(\.running)
        let totalMemory = running.reduce(UInt64(0)) { $0 + $1.memoryBytes }
        let presetCount = entries.filter { $0.preset != nil }.count
        let showBrowserTag = activeFilter == nil && browsers.count > 1

        let editingPresetBinding = Binding<ChromePreset?>(
            get: {
                guard let id = editingPresetId else { return nil }
                return chrome.presets.first(where: { $0.id == id })
            },
            set: { editingPresetId = $0?.id }
        )

        PharosPage {
            PharosPageHeader(title: l10n.browsersAndNetwork) {
                HStack(spacing: PharosSpacing.s) {
                    PharosActionButton(chrome.sizing ? l10n.measuring : l10n.measureFolders, systemImage: "internaldrive", role: .standard) {
                        chrome.measureSizes(Array(Set(entries.map(\.config.profileKey))))
                    }
                    .controlSize(.small)
                    .disabled(chrome.sizing)
                    newInstanceButton(activeFilter)
                }
            }
        } content: {
            // 1. Upstream Signal Trunk (Clash / Mihomo harbor master strip)
            ClashDashboardSection()

            // 2. Inline Channel Filter & Telemetry Rail
            channelControlRail(
                browsers: browsers,
                activeFilter: activeFilter,
                runningCount: running.count,
                presetCount: presetCount,
                totalMemory: totalMemory
            )

            if let message = chrome.errorMessage {
                PharosBanner(kind: .error, text: message) {
                    IconButton(systemImage: "xmark", help: l10n.dismiss) { chrome.errorMessage = nil }
                }
            }

            if !chrome.chromeInstalled {
                PharosBanner(kind: .warning, text: l10n.chromeNotInstalled)
            } else if entries.isEmpty {
                VStack(spacing: PharosSpacing.m) {
                    PharosCard {
                        PharosEmptyState(
                            title: l10n.chromeEmpty,
                            systemImage: "globe",
                            message: l10n.chromeEmptyDesc
                        )
                    }
                    PharosBanner(kind: .info, text: l10n.chromeNotice)
                }
            } else {
                // 3. Stacked Horizontal Serrated Ferry Tickets (Zero Inner Scroll, Zero Table Feel)
                BrowserFerryTicketDeck(
                    entries: entries,
                    showBrowserTag: showBrowserTag,
                    onEdit: { id in editingPresetId = id }
                )
            }
        }
        .sheet(item: editingPresetBinding) { preset in
            ChromePresetEditorSheet(preset: preset) {
                editingPresetId = nil
            }
        }
        .onAppear {
            chrome.loadProfileNames(entries.map(\.config.profileKey))
            if let id = router.editingPresetId {
                editingPresetId = id
                router.editingPresetId = nil
            }
        }
        .onChange(of: router.editingPresetId) { _, id in
            if let id {
                editingPresetId = id
                router.editingPresetId = nil
            }
        }
        .onChange(of: store.lastScan) { _, _ in chrome.loadProfileNames(entries.map(\.config.profileKey)) }
    }

    // MARK: - Inline Filter & Telemetry Rail

    private func channelControlRail(
        browsers: [ChromiumBrowser],
        activeFilter: ChromiumBrowser?,
        runningCount: Int,
        presetCount: Int,
        totalMemory: UInt64
    ) -> some View {
        HStack(alignment: .center, spacing: PharosSpacing.m) {
            if browsers.count > 1 {
                HStack(spacing: 2) {
                    filterChip(title: l10n.allBrowsers, isSelected: activeFilter == nil) {
                        filter = nil
                    }
                    ForEach(browsers, id: \.self) { b in
                        filterChip(title: b.appName, isSelected: activeFilter == b) {
                            filter = b
                        }
                    }
                }
                .padding(3)
                .background(
                    Capsule(style: .continuous)
                        .fill(PharosColor.fill.opacity(0.85))
                )
            } else {
                Text(runningCount > 0 ? l10n.browserActiveChannels : l10n.browserStandbyChannels)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(PharosColor.textSecondary)
            }

            Spacer(minLength: PharosSpacing.s)

            HStack(spacing: 6) {
                Text(l10n.browserChannelsSummary(running: runningCount, presets: presetCount))
                    .font(PharosFont.captionDigits)
                    .foregroundStyle(PharosColor.textSecondary)
                if totalMemory > 0 {
                    Text("·")
                        .font(PharosFont.caption)
                        .foregroundStyle(PharosColor.textTertiary)
                    Text(ByteFormat.short(totalMemory))
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(PharosColor.textPrimary)
                }
            }
            .fixedSize()
        }
        .padding(.top, 2)
    }

    private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? PharosColor.onAccent : PharosColor.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? PharosColor.accentFill : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .animation(.easeOut(duration: 0.14), value: isSelected)
    }

    /// With a browser filter selected, "New Instance" uses that browser;
    /// otherwise it's a menu defaulting to Settings → Browsers.
    @ViewBuilder
    private func newInstanceButton(_ active: ChromiumBrowser?) -> some View {
        if let active {
            Button { editingPresetId = chrome.addPreset(browser: active) } label: {
                Label(l10n.newChromePreset, systemImage: "plus")
            }
            .buttonStyle(.pharosPrimary)
            .controlSize(.small)
        } else if chrome.installedBrowsers.count > 1 {
            Menu {
                ForEach(chrome.installedBrowsers, id: \.self) { b in
                    Button(b.appName) { editingPresetId = chrome.addPreset(browser: b) }
                }
            } label: {
                Label(l10n.newChromePreset, systemImage: "plus")
            } primaryAction: {
                editingPresetId = chrome.addPreset()
            }
            .controlSize(.small)
            .fixedSize()
        } else {
            Button { editingPresetId = chrome.addPreset() } label: {
                Label(l10n.newChromePreset, systemImage: "plus")
            }
            .buttonStyle(.pharosPrimary)
            .controlSize(.small)
        }
    }
}

typealias ChromeView = BrowserNetworkView

// MARK: - Procedural Cotton Cardstock Micro-Grain (Cached Once via Pure CoreGraphics)

private enum TicketPaperGrain {
    /// Deterministic 96×96 cotton-paper speckle and laid-fiber tile rendered once at launch.
    /// Prevents flat digital fills from looking like plastic while adding near-zero GPU cost.
    static let tile: NSImage? = {
        let size = 96
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        var seed: UInt64 = 0x5048_4152_4F53_3031
        func next() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double((seed >> 33) & 0xFFFF) / 65535.0
        }

        // Fine wood-pulp speckles
        for _ in 0..<1200 {
            let x = floor(next() * Double(size))
            let y = floor(next() * Double(size))
            let isLight = next() > 0.50
            let alpha = 0.08 + next() * 0.24
            ctx.setFillColor(red: isLight ? 1 : 0, green: isLight ? 1 : 0, blue: isLight ? 1 : 0, alpha: alpha)
            ctx.fill(CGRect(x: x, y: y, width: 1, height: 1))
        }
        // Subtle horizontal laid-paper fibers
        for _ in 0..<48 {
            let x = floor(next() * Double(size))
            let y = floor(next() * Double(size))
            let len = 3.0 + floor(next() * 8.0)
            let isLight = next() > 0.48
            ctx.setFillColor(red: isLight ? 1 : 0, green: isLight ? 1 : 0, blue: isLight ? 1 : 0, alpha: 0.08)
            ctx.fill(CGRect(x: x, y: y, width: len, height: 0.75))
        }

        guard let cg = ctx.makeImage() else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: size, height: size))
    }()
}

// MARK: - Precision Serrated Ferry Ticket Shape (Perforated Top Teeth + Bottom Stub Tear Notch)

private struct FerryTicketShape: InsettableShape {
    var toothWidth: CGFloat = 10.5
    var toothHeight: CGFloat = 4.5
    var bottomCornerRadius: CGFloat = 12
    var stubWidth: CGFloat = 204
    var notchRadius: CGFloat = 6
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> FerryTicketShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    func path(in rawRect: CGRect) -> Path {
        let rect = rawRect.insetBy(dx: insetAmount, dy: insetAmount)
        guard rect.width > 40, rect.height > toothHeight + bottomCornerRadius else {
            return Path(roundedRect: rect, cornerRadius: max(0, bottomCornerRadius))
        }

        let topSideInset: CGFloat = 5
        let span = max(0, rect.width - topSideInset * 2)
        let toothCount = max(2, Int((span / toothWidth).rounded()))
        let step = span / CGFloat(toothCount)
        let valleyY = rect.minY + toothHeight
        let peakY = rect.minY
        let r = min(bottomCornerRadius, rect.width / 2, (rect.height - toothHeight) / 2)

        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: valleyY + 3))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX + topSideInset, y: valleyY),
            control: CGPoint(x: rect.minX, y: valleyY)
        )

        // Symmetrical serrated perforation teeth across the top edge
        for i in 0..<toothCount {
            let x0 = rect.minX + topSideInset + CGFloat(i) * step
            let xMid = x0 + step * 0.5
            let x1 = x0 + step
            p.addLine(to: CGPoint(x: xMid, y: peakY))
            p.addLine(to: CGPoint(x: x1, y: valleyY))
        }

        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: valleyY + 3),
            control: CGPoint(x: rect.maxX, y: valleyY)
        )

        // Right edge down to bottom-right rounded corner
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - r))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX - r, y: rect.maxY),
            control: CGPoint(x: rect.maxX, y: rect.maxY)
        )

        // Bottom edge with semicircular tear-off punch notch aligned to the stub perforation
        let notchCenterX = rect.maxX - stubWidth + insetAmount
        let canDrawNotch = notchRadius > 1
            && notchCenterX - notchRadius > rect.minX + r + 8
            && notchCenterX + notchRadius < rect.maxX - r - 8

        if canDrawNotch {
            p.addLine(to: CGPoint(x: notchCenterX + notchRadius, y: rect.maxY))
            p.addArc(
                center: CGPoint(x: notchCenterX, y: rect.maxY),
                radius: notchRadius,
                startAngle: .degrees(0),
                endAngle: .degrees(180),
                clockwise: true
            )
        }

        // Continue bottom edge to bottom-left rounded corner
        p.addLine(to: CGPoint(x: rect.minX + r, y: rect.maxY))
        p.addQuadCurve(
            to: CGPoint(x: rect.minX, y: rect.maxY - r),
            control: CGPoint(x: rect.minX, y: rect.maxY)
        )

        p.closeSubpath()
        return p
    }
}

/// Top-edge specular rim highlight tracing just inside the serrated teeth to simulate 300gsm cardstock thickness.
private struct FerryTicketTopRimShape: Shape {
    var toothWidth: CGFloat = 10.5
    var toothHeight: CGFloat = 4.5

    func path(in rect: CGRect) -> Path {
        guard rect.width > 40 else { return Path() }
        let topSideInset: CGFloat = 5
        let span = max(0, rect.width - topSideInset * 2)
        let toothCount = max(2, Int((span / toothWidth).rounded()))
        let step = span / CGFloat(toothCount)
        let yOffset: CGFloat = 1.0
        let valleyY = rect.minY + toothHeight + yOffset
        let peakY = rect.minY + yOffset

        var p = Path()
        p.move(to: CGPoint(x: rect.minX + topSideInset, y: valleyY))
        for i in 0..<toothCount {
            let x0 = rect.minX + topSideInset + CGFloat(i) * step
            let xMid = x0 + step * 0.5
            let x1 = x0 + step
            p.addLine(to: CGPoint(x: xMid, y: peakY))
            p.addLine(to: CGPoint(x: x1, y: valleyY))
        }
        return p
    }
}

// MARK: - Tactile Cardstock Maritime Palette (Pale Maritime Blue & Charcoal / Fog Slate)

private struct FerryTicketTone {
    let surfaceTop: Color
    let surfaceMid: Color
    let surfaceBottom: Color
    let headerBandFill: Color
    let headerRuleColor: Color
    let spineColor: Color
    let topEdgeSpecular: Color
    let border: Color
    let contactShadow: Color
    let ambientShadow: Color
    let grainOpacity: Double
    let usesLightInk: Bool
    let perforationColor: Color
    let stubAccent: Color
    let barcodeColor: Color

    var surfaceGradient: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: surfaceTop, location: 0.0),
                .init(color: surfaceMid, location: 0.42),
                .init(color: surfaceBottom, location: 1.0)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static func resolve(
        isRunning: Bool,
        strategy: BrowserProxyStrategy,
        index: Int,
        scheme: ColorScheme
    ) -> FerryTicketTone {
        let alt = index % 2 == 1

        // 1. Live / Underway Vessels: Calm Maritime Steel Slate-Blue Cardstock (深钢蓝灰，与浅蓝/雾灰自然过渡)
        if isRunning {
            if scheme == .dark {
                return FerryTicketTone(
                    surfaceTop: alt ? Color(red: 0.268, green: 0.398, blue: 0.522) : Color(red: 0.228, green: 0.356, blue: 0.482),
                    surfaceMid: alt ? Color(red: 0.232, green: 0.356, blue: 0.478) : Color(red: 0.192, green: 0.314, blue: 0.435),
                    surfaceBottom: alt ? Color(red: 0.198, green: 0.314, blue: 0.428) : Color(red: 0.162, green: 0.272, blue: 0.384),
                    headerBandFill: Color(red: 0.80, green: 0.92, blue: 1.0).opacity(0.095),
                    headerRuleColor: Color(red: 0.80, green: 0.92, blue: 1.0).opacity(0.18),
                    spineColor: Color(red: 0.64, green: 0.86, blue: 1.0).opacity(0.95),
                    topEdgeSpecular: Color(red: 0.82, green: 0.93, blue: 1.0).opacity(0.42),
                    border: Color(red: 0.70, green: 0.87, blue: 1.0).opacity(0.32),
                    contactShadow: Color.black.opacity(0.58),
                    ambientShadow: Color.black.opacity(0.34),
                    grainOpacity: 0.17,
                    usesLightInk: true,
                    perforationColor: Color(red: 0.80, green: 0.92, blue: 1.0).opacity(0.28),
                    stubAccent: Color(red: 0.80, green: 0.92, blue: 1.0),
                    barcodeColor: Color.white.opacity(0.54)
                )
            } else {
                return FerryTicketTone(
                    surfaceTop: alt ? Color(red: 0.268, green: 0.352, blue: 0.432) : Color(red: 0.224, green: 0.306, blue: 0.386),
                    surfaceMid: alt ? Color(red: 0.236, green: 0.318, blue: 0.398) : Color(red: 0.196, green: 0.274, blue: 0.352),
                    surfaceBottom: alt ? Color(red: 0.208, green: 0.286, blue: 0.364) : Color(red: 0.172, green: 0.244, blue: 0.318),
                    headerBandFill: Color.white.opacity(0.075),
                    headerRuleColor: Color.white.opacity(0.14),
                    spineColor: Color(red: 0.74, green: 0.88, blue: 0.99).opacity(0.90),
                    topEdgeSpecular: Color.white.opacity(0.32),
                    border: Color(red: 0.15, green: 0.22, blue: 0.30).opacity(0.45),
                    contactShadow: Color(red: 0.08, green: 0.15, blue: 0.24).opacity(0.22),
                    ambientShadow: Color(red: 0.10, green: 0.18, blue: 0.28).opacity(0.14),
                    grainOpacity: 0.17,
                    usesLightInk: true,
                    perforationColor: Color.white.opacity(0.24),
                    stubAccent: Color(red: 0.78, green: 0.90, blue: 1.0),
                    barcodeColor: Color.white.opacity(0.50)
                )
            }
        }

        // Proxy / Clash / Node -> Soft Maritime Pale Blue Cardstock (浅蓝色)
        // Direct / System -> Cool Fog-Stone Cardstock (浅灰 / 灰)
        let usesProxySeaLane: Bool = {
            switch strategy {
            case .clashMixedPort, .custom:
                return true
            case .node(let name, _):
                return name != "DIRECT"
            case .direct, .followSystem:
                return false
            }
        }()

        if usesProxySeaLane {
            if scheme == .dark {
                return FerryTicketTone(
                    surfaceTop: alt ? Color(red: 0.145, green: 0.200, blue: 0.258) : Color(red: 0.118, green: 0.168, blue: 0.222),
                    surfaceMid: alt ? Color(red: 0.126, green: 0.178, blue: 0.232) : Color(red: 0.102, green: 0.148, blue: 0.198),
                    surfaceBottom: alt ? Color(red: 0.110, green: 0.156, blue: 0.206) : Color(red: 0.088, green: 0.130, blue: 0.176),
                    headerBandFill: Color(red: 0.72, green: 0.87, blue: 1.0).opacity(0.065),
                    headerRuleColor: Color(red: 0.72, green: 0.87, blue: 1.0).opacity(0.14),
                    spineColor: Color(red: 0.45, green: 0.68, blue: 0.88).opacity(0.76),
                    topEdgeSpecular: Color(red: 0.74, green: 0.88, blue: 1.0).opacity(0.28),
                    border: Color(red: 0.60, green: 0.80, blue: 0.98).opacity(0.22),
                    contactShadow: Color.black.opacity(0.55),
                    ambientShadow: Color.black.opacity(0.30),
                    grainOpacity: 0.15,
                    usesLightInk: true,
                    perforationColor: Color(red: 0.72, green: 0.86, blue: 1.0).opacity(0.22),
                    stubAccent: Color(red: 0.66, green: 0.84, blue: 0.98),
                    barcodeColor: Color(red: 0.74, green: 0.88, blue: 1.0).opacity(0.44)
                )
            } else {
                return FerryTicketTone(
                    surfaceTop: alt ? Color(red: 0.874, green: 0.925, blue: 0.966) : Color(red: 0.916, green: 0.952, blue: 0.980),
                    surfaceMid: alt ? Color(red: 0.838, green: 0.900, blue: 0.952) : Color(red: 0.876, green: 0.926, blue: 0.966),
                    surfaceBottom: alt ? Color(red: 0.802, green: 0.874, blue: 0.936) : Color(red: 0.840, green: 0.900, blue: 0.950),
                    headerBandFill: Color(red: 0.16, green: 0.34, blue: 0.50).opacity(0.075),
                    headerRuleColor: Color(red: 0.22, green: 0.40, blue: 0.56).opacity(0.20),
                    spineColor: Color(red: 0.32, green: 0.53, blue: 0.71).opacity(0.85),
                    topEdgeSpecular: Color.white.opacity(0.88),
                    border: Color(red: 0.46, green: 0.61, blue: 0.74).opacity(0.50),
                    contactShadow: Color(red: 0.08, green: 0.16, blue: 0.26).opacity(0.15),
                    ambientShadow: Color(red: 0.10, green: 0.20, blue: 0.32).opacity(0.09),
                    grainOpacity: 0.20,
                    usesLightInk: false,
                    perforationColor: Color(red: 0.22, green: 0.38, blue: 0.52).opacity(0.28),
                    stubAccent: Color(red: 0.14, green: 0.31, blue: 0.48),
                    barcodeColor: Color(red: 0.14, green: 0.25, blue: 0.36).opacity(0.52)
                )
            }
        }

        // Direct / System Standby Tickets: Calm Fog-Stone Cardstock (Light) / Neutral Matte Graphite (Dark, zero blue cast)
        if scheme == .dark {
            return FerryTicketTone(
                surfaceTop: alt ? Color(red: 0.248, green: 0.249, blue: 0.254) : Color(red: 0.215, green: 0.216, blue: 0.220),
                surfaceMid: alt ? Color(red: 0.220, green: 0.221, blue: 0.226) : Color(red: 0.188, green: 0.189, blue: 0.193),
                surfaceBottom: alt ? Color(red: 0.194, green: 0.195, blue: 0.200) : Color(red: 0.165, green: 0.166, blue: 0.170),
                headerBandFill: Color.white.opacity(0.05),
                headerRuleColor: Color.white.opacity(0.11),
                spineColor: Color(red: 0.64, green: 0.64, blue: 0.66).opacity(0.62),
                topEdgeSpecular: Color.white.opacity(0.26),
                border: Color.white.opacity(0.16),
                contactShadow: Color.black.opacity(0.52),
                ambientShadow: Color.black.opacity(0.26),
                grainOpacity: 0.16,
                usesLightInk: true,
                perforationColor: Color.white.opacity(0.20),
                stubAccent: Color.white.opacity(0.80),
                barcodeColor: Color.white.opacity(0.42)
            )
        } else {
            return FerryTicketTone(
                surfaceTop: alt ? Color(red: 0.922, green: 0.932, blue: 0.944) : Color(red: 0.958, green: 0.964, blue: 0.972),
                surfaceMid: alt ? Color(red: 0.892, green: 0.904, blue: 0.918) : Color(red: 0.928, green: 0.936, blue: 0.946),
                surfaceBottom: alt ? Color(red: 0.862, green: 0.876, blue: 0.894) : Color(red: 0.898, green: 0.908, blue: 0.922),
                headerBandFill: Color.black.opacity(0.042),
                headerRuleColor: Color.black.opacity(0.10),
                spineColor: Color(red: 0.38, green: 0.43, blue: 0.49).opacity(0.68),
                topEdgeSpecular: Color.white.opacity(0.92),
                border: Color.black.opacity(0.14),
                contactShadow: Color.black.opacity(0.13),
                ambientShadow: Color.black.opacity(0.07),
                grainOpacity: 0.21,
                usesLightInk: false,
                perforationColor: Color.black.opacity(0.18),
                stubAccent: Color(red: 0.22, green: 0.26, blue: 0.32),
                barcodeColor: Color.black.opacity(0.44)
            )
        }
    }

    var primaryText: Color {
        usesLightInk ? Color.white.opacity(0.96) : Color(red: 0.09, green: 0.12, blue: 0.16)
    }

    var secondaryText: Color {
        usesLightInk ? Color.white.opacity(0.68) : Color(red: 0.25, green: 0.31, blue: 0.38)
    }

    var tertiaryText: Color {
        usesLightInk ? Color.white.opacity(0.48) : Color(red: 0.39, green: 0.46, blue: 0.54)
    }

    var controlFill: Color {
        usesLightInk ? Color.white.opacity(0.12) : Color.black.opacity(0.065)
    }

    var activePillFill: Color {
        usesLightInk ? Color.white.opacity(0.94) : Color(red: 0.13, green: 0.16, blue: 0.20)
    }

    var activePillText: Color {
        usesLightInk ? Color(red: 0.10, green: 0.13, blue: 0.17) : Color.white.opacity(0.96)
    }

    var trackFill: Color {
        usesLightInk ? Color.white.opacity(0.09) : Color.black.opacity(0.055)
    }
}

// MARK: - Stacked Horizontal Ferry Ticket Deck (Dashboard-Style Overlap & Scroll-Safe Dwell)

private struct BrowserFerryTicketDeck: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let entries: [ChromeStore.Entry]
    let showBrowserTag: Bool
    let onEdit: (String) -> Void

    @State private var pinnedKey: String?
    @State private var hoveredKey: String?
    @State private var interactionLockedKey: String?
    @State private var isInsideDeck = false
    @State private var pendingHoverTask: Task<Void, Never>?
    @State private var collapseTask: Task<Void, Never>?

    private let stackOverlap: CGFloat = 22

    var body: some View {
        VStack(spacing: -stackOverlap) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                let key = entry.config.profileKey
                let isLast = index == entries.count - 1
                let isExpanded = isTicketExpanded(key: key, index: index, isLast: isLast)

                BrowserFerryTicketCard(
                    entry: entry,
                    index: index,
                    isLast: isLast,
                    isExpanded: isExpanded,
                    isPinned: pinnedKey == key,
                    stackOverlap: stackOverlap,
                    showBrowserTag: showBrowserTag,
                    onHoverEnter: {
                        collapseTask?.cancel()
                        collapseTask = nil
                        isInsideDeck = true
                        scheduleHoverFocus(key)
                    },
                    onTogglePin: {
                        togglePin(key)
                    },
                    onInteractionLockChanged: { locked in
                        if locked {
                            interactionLockedKey = key
                            pinnedKey = key
                        } else if interactionLockedKey == key {
                            interactionLockedKey = nil
                        }
                    },
                    onEdit: onEdit
                )
                .zIndex(Double(index) + (isExpanded ? 0.45 : 0))
            }
        }
        .padding(.bottom, PharosSpacing.s)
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
        .onAppear {
            if pinnedKey == nil, let first = entries.first {
                pinnedKey = first.config.profileKey
            }
        }
        .onDisappear {
            cancelHoverTasks()
        }
    }

    private func isTicketExpanded(key: String, index: Int, isLast: Bool) -> Bool {
        if entries.count == 1 { return true }
        if interactionLockedKey == key { return true }
        if pinnedKey == key { return true }
        if hoveredKey == key { return true }
        return false
    }

    private func togglePin(_ key: String) {
        let next: String? = (pinnedKey == key) ? nil : key
        if reduceMotion {
            pinnedKey = next
        } else {
            withAnimation(.spring(duration: 0.24, bounce: 0.03)) {
                pinnedKey = next
            }
        }
    }

    private func scheduleHoverFocus(_ key: String) {
        guard hoveredKey != key else {
            pendingHoverTask?.cancel()
            pendingHoverTask = nil
            return
        }
        pendingHoverTask?.cancel()
        let dwellMs = hoveredKey == nil ? 90 : 45
        pendingHoverTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(dwellMs))
            guard !Task.isCancelled, isInsideDeck else { return }
            setHovered(key)
        }
    }

    private func setHovered(_ key: String?) {
        guard hoveredKey != key else { return }
        if reduceMotion {
            hoveredKey = key
        } else {
            withAnimation(.spring(duration: 0.24, bounce: 0.03)) {
                hoveredKey = key
            }
        }
    }

    private func scheduleCollapse() {
        collapseTask?.cancel()
        collapseTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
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

// MARK: - Horizontal Maritime Ferry Ticket Card

private struct BrowserFerryTicketCard: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var clash = ClashStore.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme

    let entry: ChromeStore.Entry
    let index: Int
    let isLast: Bool
    let isExpanded: Bool
    let isPinned: Bool
    let stackOverlap: CGFloat
    let showBrowserTag: Bool
    let onHoverEnter: () -> Void
    let onTogglePin: () -> Void
    let onInteractionLockChanged: (Bool) -> Void
    let onEdit: (String) -> Void

    @State private var armedRemove = false
    @State private var copiedCommand = false
    @State private var showCustomProxyPrompt = false
    @State private var customProxyInput = ""
    @State private var hotSwitchToast: String? = nil
    @State private var showRelaunchAlert = false
    @State private var pendingRelaunchTarget: ChromeConfig? = nil
    @State private var pendingRelaunchModeName: String = ""
    @State private var showNodePopover = false

    private let toothWidth: CGFloat = 10.5
    private let toothHeight: CGFloat = 4.5
    private let stubWidth: CGFloat = 204
    private let notchRadius: CGFloat = 6

    private var serialCode: String {
        String(format: "CH-%02d", index + 1)
    }

    var body: some View {
        let c = entry.config
        let isLive = entry.isRunning
        let tone = FerryTicketTone.resolve(
            isRunning: isLive,
            strategy: c.proxyStrategy,
            index: index,
            scheme: scheme
        )
        let ticketShape = FerryTicketShape(
            toothWidth: toothWidth,
            toothHeight: toothHeight,
            bottomCornerRadius: 12,
            stubWidth: stubWidth,
            notchRadius: notchRadius
        )
        let bottomTuckPadding: CGFloat = isLast ? 14 : (isExpanded ? stackOverlap + 14 : stackOverlap + 6)

        VStack(alignment: .leading, spacing: 0) {
            // Top Printed Pass Header Band right beneath the serrated teeth
            HStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("\(l10n.ticketPassCode) · \(serialCode)")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(1.0)
                        .foregroundStyle(tone.tertiaryText)

                    if let port = c.debugPort {
                        Text("PORT :\(String(port))")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .tracking(0.5)
                            .foregroundStyle(tone.stubAccent)
                    }

                    if showBrowserTag {
                        Text(c.browser.appName.uppercased())
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .tracking(0.6)
                            .foregroundStyle(tone.tertiaryText)
                    }

                    Spacer(minLength: 4)
                }
                .padding(.leading, 18)
                .padding(.trailing, PharosSpacing.m)
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 5) {
                    statusDot(isLive: isLive, tone: tone)
                    Text(isLive ? l10n.ticketStatusLive : l10n.ticketStatusStandby)
                        .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                        .tracking(0.9)
                        .foregroundStyle(isLive ? PharosColor.success : tone.tertiaryText)
                }
                .padding(.horizontal, PharosSpacing.m)
                .frame(width: stubWidth, alignment: .trailing)
            }
            .padding(.top, toothHeight + 5)
            .padding(.bottom, 5)
            .background(tone.headerBandFill)

            // Crisp Swiss horizontal divider beneath header band
            Rectangle()
                .fill(tone.headerRuleColor)
                .frame(height: 0.5)

            // Main Boarding Body (Left) + Perforated Tear Line + Tear-Off Stub (Right)
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 10) {
                    // Vessel Identity + Two-Column Swiss Boarding Metadata
                    HStack(alignment: .bottom, spacing: PharosSpacing.m) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(displayName(c))
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(tone.primaryText)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            HStack(spacing: 16) {
                                // Column 1: Sea Lane / Route
                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(l10n.ticketRouteCaption)
                                        .font(.system(size: 8, weight: .semibold))
                                        .tracking(0.9)
                                        .foregroundStyle(tone.tertiaryText)
                                    Text(routeOriginLabel(c))
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced).monospacedDigit())
                                        .foregroundStyle(tone.stubAccent)
                                        .lineLimit(1)
                                }

                                // Column 2: Profile / Destination
                                VStack(alignment: .leading, spacing: 1.5) {
                                    Text(l10n.ticketProfileCaption)
                                        .font(.system(size: 8, weight: .semibold))
                                        .tracking(0.9)
                                        .foregroundStyle(tone.tertiaryText)
                                    Text(folderMetaLabel(c))
                                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                                        .foregroundStyle(tone.secondaryText)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                            }
                        }

                        Spacer(minLength: 0)
                    }

                    // Expanded Lower Deck: Monochrome 5-Way Routing Patchbay + Warnings
                    if isExpanded {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .center, spacing: PharosSpacing.s) {
                                routingPatchbay(c, tone: tone)

                                if let toast = hotSwitchToast {
                                    Text(toast)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .foregroundStyle(PharosColor.success)
                                        .lineLimit(1)
                                        .transition(.opacity)
                                }
                            }

                            if let preset = entry.preset, let r = entry.running, r.config != preset.config {
                                HStack(spacing: PharosSpacing.s) {
                                    Text(l10n.presetDiffers)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(PharosColor.amber)
                                        .lineLimit(1)
                                    Button(l10n.updatePreset) { chrome.adopt(r, into: preset.id) }
                                        .buttonStyle(.pharos)
                                        .controlSize(.mini)
                                }
                            }

                            ForEach(warnings(c), id: \.self) { w in
                                Text(w)
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(PharosColor.amber)
                                    .lineLimit(2)
                            }
                        }
                        .padding(.top, 2)
                        .transition(.opacity)
                    }
                }
                .padding(.leading, 18)
                .padding(.trailing, PharosSpacing.m)
                .padding(.top, 10)
                .padding(.bottom, bottomTuckPadding)
                .frame(maxWidth: .infinity, alignment: .topLeading)

                // Vertical Perforated Tear Line running straight down to the semicircular bottom notch
                TicketPerforationLine(color: tone.perforationColor)
                    .frame(width: 1)
                    .padding(.top, 2)
                    .padding(.bottom, notchRadius + 1)

                // Right Tear-Off Boarding Stub
                VStack(alignment: .trailing, spacing: 8) {
                    HStack(alignment: .center, spacing: 6) {
                        VStack(alignment: .leading, spacing: 1.5) {
                            if let r = entry.running {
                                Text(l10n.ticketMemoryCaption)
                                    .font(.system(size: 8, weight: .semibold))
                                    .tracking(0.9)
                                    .foregroundStyle(tone.tertiaryText)
                                Text(ByteFormat.short(r.memoryBytes))
                                    .font(.system(size: 14.5, weight: .bold, design: .monospaced).monospacedDigit())
                                    .foregroundStyle(tone.primaryText)
                                    .fixedSize()
                            } else if let size = chrome.folderSizes[c.profileKey] {
                                Text(l10n.ticketProfileCaption)
                                    .font(.system(size: 8, weight: .semibold))
                                    .tracking(0.9)
                                    .foregroundStyle(tone.tertiaryText)
                                Text(ByteFormat.short(size))
                                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced).monospacedDigit())
                                    .foregroundStyle(tone.secondaryText)
                                    .fixedSize()
                            } else {
                                Text(serialCode)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(tone.tertiaryText)
                                    .fixedSize()
                            }
                        }

                        Spacer(minLength: 4)

                        // Dedicated 1-click Copy Launch Command button
                        Button {
                            chrome.copyCommand(c)
                            copiedCommand = true
                        } label: {
                            Image(systemName: copiedCommand ? "checkmark" : "doc.on.doc")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(copiedCommand ? PharosColor.success : tone.primaryText.opacity(0.84))
                                .frame(width: 24, height: 24)
                                .background(
                                    Circle().fill(copiedCommand ? PharosColor.success.opacity(0.16) : tone.controlFill)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(copiedCommand ? l10n.copied : l10n.copyLaunchCommand)
                        .task(id: copiedCommand) {
                            guard copiedCommand else { return }
                            try? await Task.sleep(for: .seconds(1.5))
                            copiedCommand = false
                        }

                        primaryStubAction(c, tone: tone)
                    }

                    // Expanded Stub: Compact Actions + Deterministic Boarding Barcode
                    if isExpanded {
                        VStack(alignment: .trailing, spacing: 8) {
                            HStack(spacing: 4.5) {
                                if let port = c.debugPort, entry.isRunning {
                                    stubMiniButton(l10n.browserDevToolsShort, tone: tone) {
                                        chrome.openDevToolsList(port: port)
                                    }
                                    .help(l10n.openDevToolsList)
                                }

                                stubMiniButton(l10n.browserFinderShort, tone: tone) {
                                    chrome.reveal(c)
                                }
                                .help(l10n.revealInFinder)

                                if let preset = entry.preset {
                                    stubMiniButton(l10n.browserEditShort, tone: tone) {
                                        onEdit(preset.id)
                                    }
                                }

                                Menu {
                                    if let port = c.debugPort, entry.isRunning {
                                        Button { chrome.openDevToolsList(port: port) } label: { Label(l10n.openDevToolsList, systemImage: "ladybug") }
                                    }
                                    Button { chrome.reveal(c) } label: { Label(l10n.revealInFinder, systemImage: "folder") }
                                    Button { chrome.copyCommand(c) } label: { Label(l10n.copyLaunchCommand, systemImage: "doc.on.doc") }
                                    if let r = entry.running, entry.preset == nil {
                                        Button { chrome.save(r) } label: { Label(l10n.saveChromePreset, systemImage: "star") }
                                    }
                                    if let preset = entry.preset {
                                        Button { onEdit(preset.id) } label: { Label(l10n.editCommand, systemImage: "pencil") }
                                        Divider()
                                        Button(role: .destructive) { armedRemove = true } label: {
                                            Label(entry.isRunning ? l10n.unsaveChromePreset : l10n.removeFavorite, systemImage: "trash")
                                        }
                                    }
                                } label: {
                                    Image(systemName: "ellipsis")
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundStyle(tone.secondaryText)
                                        .frame(width: 22, height: 22)
                                        .background(Circle().fill(tone.controlFill))
                                }
                                .menuStyle(.borderlessButton)
                                .menuIndicator(.hidden)
                                .fixedSize()
                                .help(l10n.moreActions)
                            }

                            TicketBarcodeView(seedKey: c.profileKey, color: tone.barcodeColor)
                                .frame(height: 15)
                        }
                        .transition(.opacity)
                    } else if isLast {
                        TicketBarcodeView(seedKey: c.profileKey, color: tone.barcodeColor)
                            .frame(height: 12)
                    }
                }
                .padding(.horizontal, PharosSpacing.m)
                .padding(.top, 10)
                .padding(.bottom, bottomTuckPadding)
                .frame(width: stubWidth, alignment: .topTrailing)
            }
        }
        .background {
            ZStack(alignment: .leading) {
                // 1. Directional cardstock lighting gradient
                tone.surfaceGradient

                // 2. Procedural cotton-paper fiber grain
                if let grain = TicketPaperGrain.tile {
                    Image(nsImage: grain)
                        .resizable(resizingMode: .tile)
                        .opacity(tone.grainOpacity)
                        .allowsHitTesting(false)
                }

                // 3. Left printed ticket anchor spine
                Rectangle()
                    .fill(tone.spineColor)
                    .frame(width: 4.5)
                    .allowsHitTesting(false)
            }
        }
        .clipShape(ticketShape)
        .overlay(
            FerryTicketTopRimShape(toothWidth: toothWidth, toothHeight: toothHeight)
                .stroke(tone.topEdgeSpecular, lineWidth: 0.75)
                .allowsHitTesting(false)
        )
        .overlay(
            ticketShape.strokeBorder(tone.border, lineWidth: 0.65)
                .allowsHitTesting(false)
        )
        .shadow(
            color: tone.contactShadow,
            radius: 1.6,
            x: 0,
            y: -1.2
        )
        .shadow(
            color: tone.ambientShadow,
            radius: isExpanded ? 11 : 6,
            x: 0,
            y: isExpanded ? 3 : -2
        )
        .contentShape(ticketShape)
        .onTapGesture {
            onTogglePin()
        }
        .onHover { hovering in
            if hovering {
                onHoverEnter()
            }
        }
        .onChange(of: showNodePopover) { _, open in
            onInteractionLockChanged(open || showCustomProxyPrompt || armedRemove)
        }
        .onChange(of: showCustomProxyPrompt) { _, open in
            onInteractionLockChanged(open || showNodePopover || armedRemove)
        }
        .onChange(of: armedRemove) { _, armed in
            onInteractionLockChanged(armed || showNodePopover || showCustomProxyPrompt)
        }
        .help(detailedTooltip(c))
        .alert(l10n.customProxyPrompt, isPresented: $showCustomProxyPrompt) {
            TextField(l10n.customProxyHint, text: $customProxyInput)
            Button(l10n.save) {
                let trimmed = customProxyInput.trimmingCharacters(in: .whitespaces)
                if !trimmed.isEmpty {
                    applyCustomProxy(trimmed)
                }
            }
            Button(l10n.cancel, role: .cancel) {}
        }
        .alert(l10n.relaunchBrowserTitle, isPresented: $showRelaunchAlert) {
            Button(l10n.cancel, role: .cancel) {
                pendingRelaunchTarget = nil
                pendingRelaunchModeName = ""
            }
            Button(l10n.relaunchNow, role: .destructive) {
                if let target = pendingRelaunchTarget {
                    confirmAndExecuteRelaunch(target: target)
                }
            }
        } message: {
            Text(l10n.relaunchBrowserMessage(pendingRelaunchModeName))
        }
    }

    // MARK: - Ticket Subviews

    @ViewBuilder
    private func statusDot(isLive: Bool, tone: FerryTicketTone) -> some View {
        if isLive {
            Circle()
                .fill(PharosColor.success)
                .frame(width: 7, height: 7)
                .shadow(color: PharosColor.success.opacity(0.55), radius: 3)
        } else {
            Circle()
                .strokeBorder(tone.tertiaryText, lineWidth: 1.25)
                .frame(width: 7, height: 7)
        }
    }

    @ViewBuilder
    private func primaryStubAction(_ c: ChromeConfig, tone: FerryTicketTone) -> some View {
        if armedRemove, let preset = entry.preset {
            PharosConfirmButton(
                title: entry.isRunning ? l10n.unsaveChromePreset : l10n.removeFavorite,
                systemImage: "trash",
                confirmTitle: l10n.removeConfirm
            ) {
                chrome.remove(id: preset.id)
                armedRemove = false
            }
        } else if let r = entry.running {
            if chrome.stubborn.contains(r.id) {
                Button {
                    chrome.forceQuit(r, removed: store.removeChromeLocally) { await store.refresh() }
                } label: {
                    Text(l10n.forceKill)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4.5)
                        .background(Capsule(style: .continuous).fill(PharosColor.error))
                }
                .buttonStyle(.plain)
                .help(l10n.stillRunning)
            } else {
                PharosConfirmButton(
                    title: l10n.quitChrome,
                    systemImage: "power",
                    confirmTitle: l10n.quitConfirm,
                    workingTitle: l10n.quitting,
                    isWorking: chrome.quitting.contains(r.id)
                ) {
                    chrome.quit(r, removed: store.removeChromeLocally) { await store.refresh() }
                }
            }
        } else if entry.preset != nil {
            Button {
                chrome.startWithNodeCheck(entry.config, running: store.chrome, listening: store.state.listeningPorts)
                Task {
                    try? await Task.sleep(for: .seconds(1))
                    await store.refresh()
                }
            } label: {
                Text(l10n.startChrome)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(tone.activePillText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 4.5)
                    .background(Capsule(style: .continuous).fill(tone.activePillFill))
            }
            .buttonStyle(.plain)
        }
    }

    private func stubMiniButton(_ title: String, tone: FerryTicketTone, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(tone.secondaryText)
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3.5)
                .background(Capsule(style: .continuous).fill(tone.controlFill))
        }
        .buttonStyle(.plain)
    }

    private func routingPatchbay(_ c: ChromeConfig, tone: FerryTicketTone) -> some View {
        let clashPort = clash.snapshot.mixedPort > 0 ? clash.snapshot.mixedPort : 7890
        return BrowserRouteFlowLayout(spacing: 3, lineSpacing: 4) {
            routeSegment(title: l10n.proxySystemShort, isSelected: isFollowSystem(c), tone: tone) {
                applyProxyFollowSystem(c)
            }
            .help(l10n.proxyFollowSystemDesc)

            routeSegment(title: l10n.proxyDirectShort, isSelected: isPureDirect(c), tone: tone) {
                applyProxyDirect(c)
            }
            .help(l10n.proxyDirect)

            routeSegment(title: l10n.proxyClashShort, isSelected: isClashMixed(c), tone: tone) {
                applyProxyClashMixed(c)
            }
            .help("\(l10n.proxyClashPill) (:\(clashPort))")

            nodeSegment(c, tone: tone)

            customSegment(c, tone: tone)
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .fill(tone.trackFill)
        )
    }

    private func routeSegment(
        title: String,
        isSelected: Bool,
        tone: FerryTicketTone,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? tone.activePillText : tone.secondaryText)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? tone.activePillFill : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func nodeSegment(_ c: ChromeConfig, tone: FerryTicketTone) -> some View {
        let isSelected = isNodeSelected(c)
        let labelText = isSelected ? "\(currentNodeTitle(c)) :\(c.dedicatedProxyPort)" : l10n.proxyNodeShort

        return Button {
            showNodePopover = true
        } label: {
            HStack(spacing: 3) {
                Text(labelText)
                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium).monospacedDigit())
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: isSelected ? 156 : 64, alignment: .leading)
                    .fixedSize(horizontal: !isSelected, vertical: true)
                Image(systemName: "chevron.down")
                    .font(.system(size: 7.5, weight: .semibold))
                    .opacity(isSelected ? 0.78 : 0.55)
            }
            .foregroundStyle(isSelected ? tone.activePillText : tone.secondaryText)
            .padding(.horizontal, 8.5)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? tone.activePillFill : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showNodePopover, arrowEdge: .bottom) {
            NodePickerPopover(
                config: c,
                currentNode: currentNodeTitle(c),
                onSelect: { nodeName in
                    showNodePopover = false
                    applyProxyNode(nodeName, config: c)
                }
            )
        }
    }

    private func customSegment(_ c: ChromeConfig, tone: FerryTicketTone) -> some View {
        let isSelected = isCustomSelected(c)
        let labelText = isSelected ? compactProxyLabel(c.proxyServer ?? l10n.proxyCustomShort) : l10n.proxyCustomShort

        return Button {
            customProxyInput = c.proxyServer ?? ""
            showCustomProxyPrompt = true
        } label: {
            Text(labelText)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium).monospacedDigit())
                .foregroundStyle(isSelected ? tone.activePillText : tone.secondaryText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: isSelected ? 124 : nil)
                .padding(.horizontal, 8.5)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isSelected ? tone.activePillFill : Color.clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Proxy Logic & Telemetry Helpers

    private func isFollowSystem(_ c: ChromeConfig) -> Bool {
        if case .followSystem = c.proxyStrategy { return true }
        return false
    }

    private func isPureDirect(_ c: ChromeConfig) -> Bool {
        c.proxyStrategy.isDirect
    }

    private func isClashMixed(_ c: ChromeConfig) -> Bool {
        if case .clashMixedPort = c.proxyStrategy { return true }
        return false
    }

    private func isNodeSelected(_ c: ChromeConfig) -> Bool {
        if case .node(let name, _) = c.proxyStrategy { return name != "DIRECT" }
        return false
    }

    private func isCustomSelected(_ c: ChromeConfig) -> Bool {
        if case .custom = c.proxyStrategy { return true }
        return false
    }

    private func currentNodeTitle(_ c: ChromeConfig) -> String {
        if case .node(let name, _) = c.proxyStrategy, name != "DIRECT" { return name }
        if let name = c.proxyNodeName, !name.isEmpty, name != "DIRECT" { return name }
        return l10n.proxyExitNode
    }

    private func compactProxyLabel(_ raw: String) -> String {
        raw.replacingOccurrences(of: "http://", with: "")
            .replacingOccurrences(of: "https://", with: "")
            .replacingOccurrences(of: "socks5://", with: "socks5:")
    }

    private func routeOriginLabel(_ c: ChromeConfig) -> String {
        switch c.proxyStrategy {
        case .followSystem: return l10n.browserSignalSystem
        case .direct: return l10n.browserSignalDirect
        case .clashMixedPort(let port): return "CLASH :\(port)"
        case .node(let name, let port):
            return name == "DIRECT" ? l10n.browserSignalDirect : "\(name) :\(port)"
        case .custom(let s):
            return compactProxyLabel(s)
        }
    }

    private func folderMetaLabel(_ c: ChromeConfig) -> String {
        var parts: [String] = []
        parts.append(c.isDefaultProfile ? l10n.defaultProfile : (c.profileKey as NSString).lastPathComponent)
        let accounts = chrome.profileNames[c.profileKey] ?? []
        if let first = accounts.first {
            parts.append(accounts.count > 1 ? "\(first) +\(accounts.count - 1)" : first)
        } else if let url = c.startURL, let host = URL(string: url)?.host, !host.isEmpty {
            parts.append(host)
        }
        return parts.joined(separator: " · ")
    }

    private func modeDisplayName(_ c: ChromeConfig) -> String {
        switch c.proxyStrategy {
        case .followSystem: return l10n.proxySystemPill
        case .direct: return l10n.proxyDirectPill
        case .clashMixedPort(let port): return "\(l10n.proxyClashPill) (:\(port))"
        case .node(let name, _): return name
        case .custom(let s): return s
        }
    }

    private func requestRelaunch(target: ChromeConfig, modeName: String) {
        pendingRelaunchTarget = target
        pendingRelaunchModeName = modeName
        showRelaunchAlert = true
    }

    private func confirmAndExecuteRelaunch(target: ChromeConfig) {
        guard let r = entry.running else { return }
        chrome.updateProxyStrategy(target.proxyStrategy, for: entry)
        Task {
            if case .node(let name, _) = target.proxyStrategy, clash.snapshot.isRunning {
                try? await clash.ensureInstanceListener(config: target)
                _ = await clash.switchProxy(groupName: target.dedicatedGroupName, nodeName: name)
            }
            chrome.relaunch(r, with: target) {
                await store.refresh()
            }
            let modeName = modeDisplayName(target)
            withAnimation { hotSwitchToast = l10n.relaunchSuccessToast(modeName) }
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation { hotSwitchToast = nil }
        }
    }

    private func applyProxyFollowSystem(_ c: ChromeConfig) {
        let strategy = BrowserProxyStrategy.followSystem
        if let r = entry.running {
            if case .followSystem = r.config.proxyStrategy { return }
            var target = r.config
            target.proxyStrategy = strategy
            requestRelaunch(target: target, modeName: l10n.proxySystemPill)
        } else {
            chrome.updateProxyStrategy(strategy, for: entry)
        }
    }

    private func applyProxyDirect(_ c: ChromeConfig) {
        let strategy = BrowserProxyStrategy.direct
        if let r = entry.running {
            if r.config.proxyStrategy.isDirect { return }
            var target = r.config
            target.proxyStrategy = strategy
            requestRelaunch(target: target, modeName: l10n.proxyDirectPill)
        } else {
            chrome.updateProxyStrategy(strategy, for: entry)
        }
    }

    private func applyProxyClashMixed(_ c: ChromeConfig) {
        let port = clash.snapshot.mixedPort > 0 ? clash.snapshot.mixedPort : 7890
        let strategy = BrowserProxyStrategy.clashMixedPort(port)
        if let r = entry.running {
            if case .clashMixedPort(let p) = r.config.proxyStrategy, p == port { return }
            var target = r.config
            target.proxyStrategy = strategy
            requestRelaunch(target: target, modeName: "\(l10n.proxyClashPill) (:\(port))")
        } else {
            chrome.updateProxyStrategy(strategy, for: entry)
        }
    }

    private func applyProxyNode(_ name: String, config: ChromeConfig) {
        let port = config.dedicatedProxyPort
        let strategy = BrowserProxyStrategy.node(name: name, port: port)
        if let r = entry.running {
            let isAlreadyOnDedicatedPort = r.config.proxyServer == "http://127.0.0.1:\(port)"
            if isAlreadyOnDedicatedPort && clash.snapshot.isRunning {
                chrome.updateProxyStrategy(strategy, for: entry)
                Task {
                    let ok = await clash.switchProxy(groupName: config.dedicatedGroupName, nodeName: name)
                    if ok {
                        withAnimation { hotSwitchToast = l10n.proxyNodeSwitchedToast(name, port) }
                        try? await Task.sleep(for: .seconds(2.5))
                        withAnimation { hotSwitchToast = nil }
                    }
                }
            } else {
                var target = r.config
                target.proxyStrategy = strategy
                target.proxyNodeName = name
                requestRelaunch(target: target, modeName: name)
            }
        } else {
            chrome.updateProxyStrategy(strategy, for: entry)
        }
    }

    private func applyCustomProxy(_ proxyUrl: String) {
        let strategy = BrowserProxyStrategy.custom(proxyUrl)
        if let r = entry.running {
            if case .custom(let cur) = r.config.proxyStrategy, cur == proxyUrl { return }
            var target = r.config
            target.proxyStrategy = strategy
            requestRelaunch(target: target, modeName: proxyUrl)
        } else {
            chrome.updateProxyStrategy(strategy, for: entry)
        }
    }

    private func detailedTooltip(_ c: ChromeConfig) -> String {
        var lines: [String] = [
            "\(l10n.profileFolder): \(c.isDefaultProfile ? l10n.defaultProfile : c.profileKey)",
            "\(l10n.proxy): \(c.proxyServer ?? l10n.proxyFollowSystemDesc)"
        ]
        if let url = c.startURL { lines.append("\(l10n.startURL): \(url)") }
        let accounts = chrome.profileNames[c.profileKey] ?? []
        if !accounts.isEmpty { lines.append("\(l10n.chromeAccounts): \(accounts.joined(separator: ", "))") }
        if !c.extraFlags.isEmpty { lines.append("\(l10n.extraFlags): \(c.extraFlags.joined(separator: " "))") }
        return lines.joined(separator: "\n")
    }

    private func warnings(_ c: ChromeConfig) -> [String] {
        guard !entry.isRunning else { return [] }
        return ChromeInstances.problems(for: c, running: store.chrome, listeningPorts: store.state.listeningPorts)
            .map { p in
                switch p {
                case .alreadyRunning: return l10n.chromeAlreadyRunning
                case .portInUse(let port): return l10n.portInUse(port)
                case .defaultProfileWithDebugPort: return l10n.defaultProfileDebugWarning
                }
            }
    }

    private func displayName(_ c: ChromeConfig) -> String {
        if let name = entry.preset?.name { return name }
        if c.isDefaultProfile { return l10n.browserMain(c.browser.appName) }
        return (c.profileKey as NSString).lastPathComponent
    }
}

// MARK: - Ticket Stub Perforation Divider & Deterministic Boarding Barcode

private struct TicketPerforationLine: View {
    let color: Color

    var body: some View {
        GeometryReader { geo in
            Path { p in
                let x = geo.size.width / 2
                p.move(to: CGPoint(x: x, y: 0))
                p.addLine(to: CGPoint(x: x, y: geo.size.height))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [2.5, 4]))
        }
    }
}

/// Deterministic high-density linear barcode rendered in pure SwiftUI Canvas from `seedKey`.
private struct TicketBarcodeView: View {
    let seedKey: String
    let color: Color

    var body: some View {
        Canvas { context, size in
            guard size.width > 24, size.height > 4 else { return }

            // FNV-1a deterministic seed from profile key so each vessel has a stable barcode
            var hash: UInt64 = 14695981039346656037
            for byte in seedKey.utf8 {
                hash ^= UInt64(byte)
                hash = hash &* 1099511628211
            }

            func nextBitPattern() -> UInt64 {
                hash = hash &* 6364136223846793005 &+ 1442695040888963407
                return (hash >> 32)
            }

            // Start guard bars
            var x: CGFloat = 0
            let guardBars: [(CGFloat, CGFloat)] = [(1.5, 1.5), (1.0, 2.0)]
            for (barW, gapW) in guardBars {
                context.fill(Path(CGRect(x: x, y: 0, width: barW, height: size.height)), with: .color(color))
                x += barW + gapW
            }

            // Data bars up to stop guard zone
            let endGuardWidth: CGFloat = 6.5
            let maxBodyX = size.width - endGuardWidth
            while x < maxBodyX - 2 {
                let v = nextBitPattern()
                let barW: CGFloat = [1.0, 1.0, 1.5, 2.2, 2.8][Int(v % 5)]
                let gapW: CGFloat = [1.2, 1.6, 2.2, 2.8][Int((v >> 4) % 4)]
                let drawW = min(barW, maxBodyX - x)
                if drawW >= 0.8 {
                    context.fill(Path(CGRect(x: x, y: 0, width: drawW, height: size.height)), with: .color(color))
                }
                x += barW + gapW
            }

            // Stop guard bars
            let stopX = size.width - 4.5
            context.fill(Path(CGRect(x: stopX, y: 0, width: 1.2, height: size.height)), with: .color(color))
            context.fill(Path(CGRect(x: stopX + 2.4, y: 0, width: 1.8, height: size.height)), with: .color(color))
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Wrapping Patchbay Pill Layout

private struct BrowserRouteFlowLayout: Layout {
    var spacing: CGFloat = 3
    var lineSpacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                x = 0
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            usedWidth = max(usedWidth, x + size.width)
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return CGSize(width: min(maxWidth, usedWidth), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let clampedWidth = min(size.width, bounds.width)
            if x > bounds.minX && x + clampedWidth > bounds.maxX + 0.5 {
                x = bounds.minX
                y += rowHeight + lineSpacing
                rowHeight = 0
            }
            view.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: clampedWidth, height: size.height)
            )
            rowHeight = max(rowHeight, size.height)
            x += clampedWidth + spacing
        }
    }
}

// MARK: - Native Sheet Preset Editor

private struct ChromePresetEditorSheet: View {
    @ObservedObject private var l10n = L10n.shared
    let preset: ChromePreset
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PharosSpacing.m) {
            HStack {
                Text(preset.name.isEmpty ? l10n.newChromePreset : preset.name)
                    .font(PharosFont.sectionTitle)
                Spacer()
                PharosCloseButton(help: l10n.dismiss, action: onDone)
            }

            ChromePresetEditor(preset: preset, onDone: onDone)
        }
        .padding(PharosSpacing.l)
        .frame(width: 440)
    }
}

private struct ChromePresetEditor: View {
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var l10n = L10n.shared
    let preset: ChromePreset
    let onDone: () -> Void

    @State private var name = ""
    @State private var browser: ChromiumBrowser = .chrome
    @State private var dir = ""
    @State private var port = ""
    @State private var proxy = ""
    @State private var nodeName = ""
    @State private var url = ""
    @State private var flags = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            field(l10n.presetName, $name, "grok 9223")
            HStack {
                Text(l10n.browserTitle).font(.system(size: 10.5)).foregroundStyle(.secondary).frame(width: 90, alignment: .leading)
                Picker("", selection: $browser) {
                    // Keep the saved browser selectable even if it was uninstalled.
                    ForEach(ChromiumBrowser.allCases.filter { chrome.isInstalled($0) || $0 == preset.config.browser },
                            id: \.self) { Text($0.appName).tag($0) }
                }
                .labelsHidden()
                .controlSize(.small)
                .fixedSize()
                Spacer()
            }
            field(l10n.profileFolder, $dir, "~/chrome-dig")
            field(l10n.debugPort, $port, "9223")
            HStack {
                Text(l10n.proxyStrategyLabel).font(.system(size: 10.5)).foregroundStyle(.secondary).frame(width: 90, alignment: .leading)
                Picker("", selection: Binding(
                    get: {
                        if proxy.isEmpty { return "system" }
                        if proxy == "direct://" { return "direct" }
                        if !nodeName.isEmpty { return "node" }
                        if proxy.contains("127.0.0.1") || proxy.contains("localhost") { return "clash" }
                        return "custom"
                    },
                    set: { sel in
                        switch sel {
                        case "system":
                            proxy = ""
                            nodeName = ""
                        case "direct":
                            proxy = "direct://"
                            nodeName = ""
                            if !flags.contains("--no-proxy-server") {
                                flags = (flags + " --no-proxy-server").trimmingCharacters(in: .whitespaces)
                            }
                        case "clash":
                            let clashPort = ClashStore.shared.snapshot.mixedPort > 0 ? ClashStore.shared.snapshot.mixedPort : 7890
                            proxy = "http://127.0.0.1:\(clashPort)"
                            nodeName = ""
                            flags = flags.replacingOccurrences(of: "--no-proxy-server", with: "").trimmingCharacters(in: .whitespaces)
                        case "node":
                            let dp = preset.config.dedicatedProxyPort
                            proxy = "http://127.0.0.1:\(dp)"
                            if nodeName.isEmpty {
                                nodeName = ClashStore.shared.nodes.first?.name ?? "DIRECT"
                            }
                            flags = flags.replacingOccurrences(of: "--no-proxy-server", with: "").trimmingCharacters(in: .whitespaces)
                        default:
                            break
                        }
                    }
                )) {
                    Text(l10n.proxyFollowSystem).tag("system")
                    Text(l10n.proxyDirect).tag("direct")
                    Text(l10n.proxyClash).tag("clash")
                    Text(l10n.proxyNodeOption).tag("node")
                    Text(l10n.proxyCustom).tag("custom")
                }
                .pickerStyle(.menu)
                .controlSize(.small)
                Spacer()
            }
            if !nodeName.isEmpty {
                HStack {
                    Text(l10n.proxyExitNode).font(.system(size: 10.5)).foregroundStyle(.secondary).frame(width: 90, alignment: .leading)
                    Picker("", selection: $nodeName) {
                        if ClashStore.shared.nodes.isEmpty {
                            Text(nodeName.isEmpty ? "DIRECT" : nodeName).tag(nodeName.isEmpty ? "DIRECT" : nodeName)
                        } else {
                            ForEach(ClashStore.shared.nodes) { n in
                                Text(n.name).tag(n.name)
                            }
                        }
                    }
                    .controlSize(.small)
                    Spacer()
                }
            }
            field(l10n.proxy, $proxy, "http://127.0.0.1:7890")
            field(l10n.startURL, $url, "https://grok.com")
            field(l10n.extraFlags, $flags, "--no-first-run --no-default-browser-check")
            if let error = validation {
                Text(error).font(.system(size: 10.5)).foregroundStyle(.red)
            }
            HStack {
                Spacer()
                Button(l10n.cancel, action: onDone).buttonStyle(.pharos).controlSize(.regular)
                Button(l10n.save) {
                    var p = preset
                    p.name = name.trimmingCharacters(in: .whitespaces).isEmpty ? preset.name : name
                    let d = dir.trimmingCharacters(in: .whitespaces)
                    p.config = ChromeConfig(
                        browser: browser,
                        userDataDir: d.isEmpty ? nil : d,
                        debugPort: UInt16(port.trimmingCharacters(in: .whitespaces)),
                        proxyServer: proxy.trimmingCharacters(in: .whitespaces).nilIfEmpty,
                        proxyNodeName: nodeName.trimmingCharacters(in: .whitespaces).nilIfEmpty,
                        startURL: url.trimmingCharacters(in: .whitespaces).nilIfEmpty,
                        extraFlags: flags.split(whereSeparator: \.isWhitespace).map(String.init))
                    chrome.update(p)
                    onDone()
                }
                .buttonStyle(.pharosPrimary)
                .controlSize(.regular)
                .keyboardShortcut(.defaultAction)
                .disabled(validation != nil)
            }
            .padding(.top, 6)
        }
        .onAppear {
            name = preset.name
            browser = preset.config.browser
            dir = preset.config.userDataDir ?? ""
            port = preset.config.debugPort.map(String.init) ?? ""
            proxy = preset.config.proxyServer ?? ""
            nodeName = preset.config.proxyNodeName ?? ""
            url = preset.config.startURL ?? ""
            flags = preset.config.extraFlags.joined(separator: " ")
        }
    }

    private var validation: String? {
        let p = port.trimmingCharacters(in: .whitespaces)
        if !p.isEmpty, UInt16(p).map({ $0 >= 1024 }) != true { return l10n.invalidPort }
        if flags.split(whereSeparator: \.isWhitespace).contains(where: { !$0.hasPrefix("-") }) { return l10n.flagsMustStartWithDash }
        return nil
    }

    private func field(_ title: String, _ text: Binding<String>, _ placeholder: String) -> some View {
        HStack {
            Text(title).font(.system(size: 10.5)).foregroundStyle(.secondary).frame(width: 90, alignment: .leading)
            TextField(placeholder, text: text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11, design: .monospaced))
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

/// Compact Chrome list for the menu-bar popover's Projects tab: running state,
/// port, memory, and start / quit. Editing lives in the main window.
struct PopoverChromeSection: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var l10n = L10n.shared
    let entries: [ChromeStore.Entry]

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(l10n.chromeTitle).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                Button {
                    AppDelegate.shared?.showMainWindow(selecting: .chrome)
                } label: {
                    Text(l10n.manage).font(.system(size: 10))
                }
                .buttonStyle(.borderless)
            }
            .padding(.horizontal, 8)
            if let message = chrome.errorMessage {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    Text(message).font(.system(size: 10)).lineLimit(2)
                    Spacer()
                    IconButton(systemImage: "xmark", help: l10n.dismiss) { chrome.errorMessage = nil }
                }
                .padding(.horizontal, 8)
            }
            ForEach(entries) { PopoverChromeRow(entry: $0) }
        }
    }
}

private struct PopoverChromeRow: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var chrome = ChromeStore.shared
    @ObservedObject private var l10n = L10n.shared
    let entry: ChromeStore.Entry
    @State private var hovering = false

    var body: some View {
        let c = entry.config
        HStack(spacing: 6) {
            RunDot(running: entry.isRunning)
            Text(name(c))
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .truncationMode(.middle)
            if c.browser != .chrome, entry.preset != nil || !c.isDefaultProfile {
                Text(c.browser.appName)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            if let port = c.debugPort {
                Text(":\(String(port))")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(Color.accentColor)
            }
            Spacer(minLength: 4)
            if let r = entry.running {
                Text(ByteFormat.short(r.memoryBytes))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(.secondary)
                if let port = c.debugPort {
                    IconButton(systemImage: "ladybug", help: l10n.openDevToolsList) { chrome.openDevToolsList(port: port) }
                }
                if entry.preset == nil {
                    IconButton(systemImage: "star", help: l10n.saveChromePreset) { chrome.save(r) }
                }
                quit(r)
            } else if entry.preset != nil {
                IconButton(systemImage: "doc.on.doc", help: l10n.copyLaunchCommand) { chrome.copyCommand(entry.config) }
                IconButton(systemImage: "play.fill", help: l10n.startChrome, tint: PharosColor.textPrimary) {
                    chrome.startWithNodeCheck(entry.config, running: store.chrome, listening: store.state.listeningPorts)
                    Task {
                        try? await Task.sleep(for: .seconds(1))
                        await store.refresh()
                    }
                }
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: PharosRadius.small + 2, style: .continuous).fill(hovering ? PharosColor.fill.opacity(0.6) : .clear))
        .animation(.easeOut(duration: 0.12), value: hovering)
        .onHover { hovering = $0 }
        .help(c.profileKey)
    }

    @ViewBuilder
    private func quit(_ r: ChromeInstance) -> some View {
        if chrome.stubborn.contains(r.id) {
            Button { chrome.forceQuit(r, removed: store.removeChromeLocally) { await store.refresh() } } label: {
                Label(l10n.forceKill, systemImage: "bolt.fill")
            }
            .buttonStyle(.pharosDestructive)
            .controlSize(.small)
            .help(l10n.stillRunning)
        } else {
            PharosConfirmButton(
                title: l10n.quitChrome,
                systemImage: "power",
                confirmTitle: l10n.quitConfirm,
                workingTitle: l10n.quitting,
                isWorking: chrome.quitting.contains(r.id),
                iconOnly: true
            ) {
                chrome.quit(r, removed: store.removeChromeLocally) { await store.refresh() }
            }
        }
    }

    private func name(_ c: ChromeConfig) -> String {
        if let preset = entry.preset { return preset.name }
        if c.isDefaultProfile { return l10n.browserMain(c.browser.appName) }
        return (c.profileKey as NSString).lastPathComponent
    }
}
