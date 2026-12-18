import SwiftUI
import PharosCore

/// Used vs. available on one volume; turns orange / red as it fills up.
struct VolumeBar: View {
    let volume: DiskVolume
    var height: CGFloat = 8

    static func tint(_ fraction: Double) -> Color {
        fraction >= 0.95 ? PharosColor.error : fraction >= 0.85 ? PharosColor.warning : PharosColor.accent
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous).fill(PharosColor.fill)
                Capsule(style: .continuous)
                    .fill(Self.tint(volume.usedFraction))
                    .frame(width: max(0, min(geo.size.width, geo.size.width * volume.usedFraction)))
            }
        }
        .frame(height: height)
    }
}

enum VolumeIcon {
    static func name(_ k: DiskVolume.Kind) -> String {
        switch k {
        case .startup, .internalDisk: return "internaldrive"
        case .external: return "externaldrive"
        case .network: return "server.rack"
        case .diskImage: return "opticaldiscdrive"
        }
    }
}

/// Popover overview: one compact row per volume, under system memory.
struct PopoverDiskSection: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(l10n.diskUsage).font(.system(size: 12, weight: .semibold))
                Spacer()
                Button {
                    AppDelegate.shared?.showMainWindow(selecting: .diskUsage)
                } label: {
                    Text(l10n.manage).font(.system(size: 10))
                }
                .buttonStyle(.borderless)
            }
            ForEach(store.volumes) { v in
                Button { store.revealVolume(v) } label: { row(v) }
                    .buttonStyle(.plain)
                    .help("\(l10n.diskOpenInFinder) · \(v.path)")
            }
        }
    }

    private func row(_ v: DiskVolume) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 5) {
                Image(systemName: VolumeIcon.name(v.kind))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                Text(v.name).font(.system(size: 11, weight: .medium)).lineLimit(1)
                if v.kind != .startup {
                    Text(l10n.diskKind(v.kind)).font(.system(size: 9)).foregroundStyle(.tertiary)
                }
                Spacer(minLength: 4)
                Text("\(ByteFormat.disk(v.used)) / \(ByteFormat.disk(v.total))")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                Text("· \(l10n.diskAvailable) \(ByteFormat.disk(v.available))")
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(v.usedFraction >= 0.85 ? VolumeBar.tint(v.usedFraction) : .green)
            }
            VolumeBar(volume: v, height: 6)
        }
        .contentShape(Rectangle())
    }
}

// MARK: - Main Window: Clean Flat Horizontal Storage View

/// Main window page: clean flat horizontal capacity bars for the startup disk and mounted volumes.
struct DiskUsageView: View {
    @EnvironmentObject var store: ProjectStore
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let volumes = store.volumes
        let primary = volumes.first { $0.kind == .startup } ?? volumes.first
        let others = volumes.filter { $0.id != primary?.id }

        PharosPage {
            PharosPageHeader(title: l10n.diskUsage) {
                PharosActionButton(l10n.diskFreeUpSpace, systemImage: "arrow.up.right", role: .standard) {
                    AppDelegate.shared?.showMainWindow(selecting: .diskCleanup)
                }
                .controlSize(.small)
            }
        } content: {
            if let primary {
                PrimaryVolumeCard(volume: primary) {
                    store.revealVolume(primary)
                }

                MountedVolumesSection(volumes: others) { volume in
                    store.revealVolume(volume)
                }
            } else {
                PharosCard {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .padding(PharosSpacing.xxl)
                }
            }
        }
    }
}

// MARK: - Flat Capacity Palette & Segment State

private enum DiskBarSegment: Hashable {
    case used
    case purgeable
    case free
}

private enum FlatDiskPalette {
    static func usedFill(fraction: Double, scheme: ColorScheme) -> Color {
        if fraction >= 0.95 { return PharosColor.error }
        if fraction >= 0.85 { return PharosColor.warning }
        return scheme == .dark
            ? Color(red: 0.22, green: 0.58, blue: 1.00)
            : Color(red: 0.04, green: 0.48, blue: 0.98)
    }

    static func purgeableFill(scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.22, green: 0.58, blue: 1.00).opacity(0.32)
            : Color(red: 0.04, green: 0.48, blue: 0.98).opacity(0.24)
    }

    static func trackFill(scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color.white.opacity(0.08)
            : Color.black.opacity(0.065)
    }
}

// MARK: - Primary Startup Volume Card

private struct PrimaryVolumeCard: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme
    @State private var hoveredSegment: DiskBarSegment?
    @State private var isFinderHovered = false
    @State private var isPathHovered = false

    let volume: DiskVolume
    let onReveal: () -> Void

    private var usedPercent: Int {
        Int((volume.usedFraction * 100).rounded())
    }

    private var metadataParts: [String] {
        var parts: [String] = []
        if let f = volume.format, !f.isEmpty { parts.append(f) }
        if let c = volume.connection, !c.isEmpty { parts.append(c) }
        return parts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            // Header: identity on left, available hero figure on right
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 8) {
                        Text(volume.name)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(PharosColor.textPrimary)
                            .lineLimit(1)

                        FlatDiskTag(text: l10n.diskKind(volume.kind))

                        if volume.usedFraction >= 0.90 {
                            FlatDiskTag(text: l10n.diskLow, tint: PharosColor.error)
                        }
                    }

                    // Quiet single-line metadata (replaces Format / Connection / Mount Point table)
                    HStack(spacing: 6) {
                        if !metadataParts.isEmpty {
                            Text(metadataParts.joined(separator: " · "))
                                .font(.system(size: 11.5))
                                .foregroundStyle(PharosColor.textSecondary)
                            Text("·")
                                .font(.system(size: 11.5))
                                .foregroundStyle(PharosColor.textTertiary)
                        }

                        Button(action: onReveal) {
                            Text(volume.path)
                                .underline(isPathHovered, color: nil)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(isPathHovered ? PharosColor.textPrimary : PharosColor.textSecondary)
                        }
                        .buttonStyle(.plain)
                        .onHover { isPathHovered = $0 }
                        .help("\(l10n.diskOpenInFinder) · \(volume.path)")
                    }
                }

                Spacer(minLength: 12)

                VStack(alignment: .trailing, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(ByteFormat.disk(volume.available))
                            .font(.system(size: 26, weight: .semibold).monospacedDigit())
                            .tracking(-0.5)
                            .foregroundStyle(
                                volume.usedFraction >= 0.85 ? VolumeBar.tint(volume.usedFraction) : PharosColor.textPrimary
                            )
                            .pharosNumericTextTransition()
                        Text(l10n.diskAvailable)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(PharosColor.textSecondary)
                    }

                    Text("\(l10n.diskTotal) \(ByteFormat.disk(volume.total))")
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(PharosColor.textTertiary)
                }
            }

            // Crisp flat segmented horizontal capacity bar
            SegmentedDiskBar(
                volume: volume,
                height: 12,
                hoveredSegment: hoveredSegment,
                onHoverSegment: { hoveredSegment = $0 }
            )

            // Clean flat legend + Finder shortcut
            HStack(alignment: .center, spacing: 12) {
                HStack(spacing: 14) {
                    legendItem(
                        segment: .used,
                        color: FlatDiskPalette.usedFill(fraction: volume.usedFraction, scheme: scheme),
                        bordered: false,
                        label: l10n.diskUsed,
                        value: ByteFormat.disk(volume.used),
                        detail: "\(usedPercent)%"
                    )

                    if volume.purgeable > 0 {
                        legendItem(
                            segment: .purgeable,
                            color: FlatDiskPalette.purgeableFill(scheme: scheme),
                            bordered: false,
                            label: l10n.diskPurgeable,
                            value: ByteFormat.disk(volume.purgeable),
                            detail: nil
                        )
                        .help(l10n.diskPurgeableHelp)
                    }

                    legendItem(
                        segment: .free,
                        color: FlatDiskPalette.trackFill(scheme: scheme),
                        bordered: true,
                        label: volume.purgeable > 0 ? l10n.diskImmediateFree : l10n.diskAvailable,
                        value: ByteFormat.disk(volume.immediatelyFree),
                        detail: nil
                    )
                }

                Spacer(minLength: 8)

                Button(action: onReveal) {
                    HStack(spacing: 4) {
                        Text(l10n.diskOpenInFinder)
                            .font(.system(size: 11.5, weight: .medium))
                        Image(systemName: "arrow.up.forward")
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(isFinderHovered ? PharosColor.textPrimary : PharosColor.textSecondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: PharosRadius.small, style: .continuous)
                            .fill(isFinderHovered ? PharosColor.fill : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .onHover { isFinderHovered = $0 }
                .animation(.easeOut(duration: 0.12), value: isFinderHovered)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .pharosSurfaceCard()
    }

    private func legendItem(
        segment: DiskBarSegment,
        color: Color,
        bordered: Bool,
        label: String,
        value: String,
        detail: String?
    ) -> some View {
        let isActive = hoveredSegment == segment
        let isDimmed = hoveredSegment != nil && !isActive

        return HStack(spacing: 6) {
            Circle()
                .fill(color)
                .overlay {
                    if bordered {
                        Circle().strokeBorder(PharosColor.separator, lineWidth: 0.75)
                    }
                }
                .frame(width: 8, height: 8)

            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(PharosColor.textSecondary)

            Text(value)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .foregroundStyle(PharosColor.textPrimary)

            if let detail {
                Text(detail)
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(PharosColor.textTertiary)
            }
        }
        .opacity(isDimmed ? 0.42 : 1.0)
        .contentShape(Rectangle())
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                hoveredSegment = hovering ? segment : (hoveredSegment == segment ? nil : hoveredSegment)
            }
        }
    }
}

// MARK: - Segmented Flat Horizontal Bar

private struct SegmentedDiskBar: View {
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.colorScheme) private var scheme

    let volume: DiskVolume
    var height: CGFloat = 12
    var hoveredSegment: DiskBarSegment? = nil
    var onHoverSegment: ((DiskBarSegment?) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let totalW = max(1, geo.size.width)
            let gap: CGFloat = 2
            let usedFrac = min(1, max(0, volume.usedFraction))
            let purgeFrac = min(max(0, 1 - usedFrac), max(0, volume.purgeableFraction))
            let hasUsed = volume.used > 0 && usedFrac > 0
            let hasPurge = volume.purgeable > 0 && purgeFrac > 0.003
            let freeFrac = max(0, 1 - usedFrac - (hasPurge ? purgeFrac : 0))
            let hasFree = freeFrac > 0.003

            let segmentCount = (hasUsed ? 1 : 0) + (hasPurge ? 1 : 0) + (hasFree ? 1 : 0)
            let usableW = max(1, totalW - gap * CGFloat(max(0, segmentCount - 1)))

            let rawUsedW = hasUsed ? max(4, usableW * usedFrac) : 0
            let rawPurgeW = hasPurge ? max(4, usableW * purgeFrac) : 0
            let clampedPurgeW = min(rawPurgeW, max(0, usableW - rawUsedW))
            let freeW = hasFree ? max(0, usableW - rawUsedW - clampedPurgeW) : 0

            let innerRadius = min(3.5, height * 0.3)

            HStack(spacing: gap) {
                if rawUsedW > 0 {
                    RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                        .fill(FlatDiskPalette.usedFill(fraction: usedFrac, scheme: scheme))
                        .frame(width: min(usableW, rawUsedW))
                        .opacity(hoveredSegment != nil && hoveredSegment != .used ? 0.36 : 1.0)
                        .onHover { onHoverSegment?($0 ? .used : nil) }
                }

                if clampedPurgeW > 0 {
                    RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                        .fill(FlatDiskPalette.purgeableFill(scheme: scheme))
                        .frame(width: clampedPurgeW)
                        .opacity(hoveredSegment != nil && hoveredSegment != .purgeable ? 0.36 : 1.0)
                        .onHover { onHoverSegment?($0 ? .purgeable : nil) }
                        .help("\(l10n.diskPurgeable) \(ByteFormat.disk(volume.purgeable)) · \(l10n.diskPurgeableHelp)")
                }

                if freeW > 0 {
                    RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                        .fill(FlatDiskPalette.trackFill(scheme: scheme))
                        .frame(width: freeW)
                        .opacity(hoveredSegment != nil && hoveredSegment != .free ? 0.45 : 1.0)
                        .onHover { onHoverSegment?($0 ? .free : nil) }
                }
            }
            .clipShape(Capsule(style: .continuous))
            .animation(.easeOut(duration: 0.14), value: hoveredSegment)
        }
        .frame(height: height)
    }
}

// MARK: - Mounted Secondary Volumes

private struct MountedVolumesSection: View {
    @ObservedObject private var l10n = L10n.shared
    let volumes: [DiskVolume]
    let onReveal: (DiskVolume) -> Void

    var body: some View {
        if volumes.isEmpty {
            HStack(spacing: 8) {
                Text(l10n.diskBayIdle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(PharosColor.textSecondary)
                Text("·")
                    .foregroundStyle(PharosColor.textTertiary)
                Text(l10n.diskBayIdleHint)
                    .font(.system(size: 12))
                    .foregroundStyle(PharosColor.textTertiary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .pharosSurfaceCard(fill: PharosColor.surfaceSecondary)
        } else {
            let combinedTotal = volumes.reduce(UInt64(0)) { $0 + $1.total }

            VStack(alignment: .leading, spacing: PharosSpacing.titleToCard) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(l10n.diskMountedBay)
                        .font(PharosFont.sectionTitle)
                        .foregroundStyle(PharosColor.textPrimary)

                    Text("\(volumes.count)")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(PharosColor.textSecondary)
                        .padding(.horizontal, 6.5)
                        .padding(.vertical, 1)
                        .background(Capsule(style: .continuous).fill(PharosColor.fill))

                    Spacer()

                    if volumes.count > 1 {
                        Text("\(l10n.diskTotal) \(ByteFormat.disk(combinedTotal))")
                            .font(PharosFont.captionDigits)
                            .foregroundStyle(PharosColor.textTertiary)
                    }
                }
                .padding(.horizontal, PharosSpacing.xs)

                VStack(spacing: 10) {
                    ForEach(volumes) { volume in
                        SecondaryVolumeRowCard(volume: volume) {
                            onReveal(volume)
                        }
                    }
                }
            }
        }
    }
}

private struct SecondaryVolumeRowCard: View {
    @ObservedObject private var l10n = L10n.shared
    @State private var isHovered = false

    let volume: DiskVolume
    let onReveal: () -> Void

    private var usedPercent: Int {
        Int((volume.usedFraction * 100).rounded())
    }

    private var metaLine: String {
        var parts: [String] = []
        if let c = volume.connection, !c.isEmpty { parts.append(c) }
        if let f = volume.format, !f.isEmpty { parts.append(f) }
        parts.append(volume.path)
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: onReveal) {
            VStack(alignment: .leading, spacing: 11) {
                HStack(alignment: .center, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Text(volume.name)
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(PharosColor.textPrimary)
                                .lineLimit(1)

                            FlatDiskTag(text: l10n.diskKind(volume.kind))

                            if volume.isReadOnly {
                                FlatDiskTag(text: l10n.diskReadOnly)
                            }

                            if volume.usedFraction >= 0.90 {
                                FlatDiskTag(text: l10n.diskLow, tint: PharosColor.error)
                            }
                        }

                        Text(metaLine)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(PharosColor.textTertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer(minLength: 12)

                    Text("\(usedPercent)%")
                        .font(.system(size: 18, weight: .semibold).monospacedDigit())
                        .foregroundStyle(
                            volume.usedFraction >= 0.85 ? VolumeBar.tint(volume.usedFraction) : PharosColor.textPrimary
                        )

                    Image(systemName: "arrow.up.forward")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(PharosColor.textSecondary)
                        .opacity(isHovered ? 0.9 : 0.35)
                }

                SegmentedDiskBar(volume: volume, height: 8)

                HStack {
                    Text("\(l10n.diskUsed) \(ByteFormat.disk(volume.used))")
                        .foregroundStyle(PharosColor.textSecondary)
                    Spacer()
                    Text("\(l10n.diskAvailable) \(ByteFormat.disk(volume.available))")
                        .fontWeight(.medium)
                        .foregroundStyle(PharosColor.textPrimary)
                    Text("/ \(ByteFormat.disk(volume.total))")
                        .foregroundStyle(PharosColor.textTertiary)
                }
                .font(.system(size: 11.5).monospacedDigit())
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .pharosSurfaceCard(
                fill: isHovered ? PharosColor.surface : PharosColor.surface,
                borderOpacityLight: isHovered ? 0.60 : 0.32
            )
            .contentShape(RoundedRectangle(cornerRadius: PharosRadius.card, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovered)
        .help("\(l10n.diskOpenInFinder) · \(volume.path)")
    }
}

// MARK: - Quiet Flat Tag

private struct FlatDiskTag: View {
    let text: String
    var tint: Color? = nil

    var body: some View {
        Text(text)
            .font(.system(size: 10.5, weight: .medium))
            .foregroundStyle(tint ?? PharosColor.textSecondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(
                Capsule(style: .continuous)
                    .fill(tint.map { $0.opacity(0.12) } ?? PharosColor.fill)
            )
    }
}
