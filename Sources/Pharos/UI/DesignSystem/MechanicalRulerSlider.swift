import AppKit
import SwiftUI

/// Mechanical tactile precision ruler slider with dense micro-ticks,
/// Gaussian hover wave undulation, and an integrated amber indicator tick.
struct MechanicalRulerSlider: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var majorStep: Int = 10
    var midStep: Int = 5
    var recommendedValue: Int? = nil
    var unit: String = "%"
    var selectionColor: Color = PharosColor.success
    var trackHeight: CGFloat = 42
    var isDisabled: Bool = false
    var onScrubChange: ((Int?) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var hoverX: CGFloat? = nil
    @State private var hoveredTick: Int? = nil
    @State private var isDragging: Bool = false
    @State private var dragTick: Int? = nil
    @State private var waveStrength: CGFloat = 0
    @State private var animatedPointerX: CGFloat = 0
    @State private var lastHapticTick: Int? = nil

    private let horizontalInset: CGFloat = 14
    private let labelHeight: CGFloat = 16

    private var activeTick: Int {
        dragTick ?? value
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let usableWidth = max(1, width - horizontalInset * 2)
            let span = CGFloat(max(1, range.upperBound - range.lowerBound))

            let xForTick: (Int) -> CGFloat = { tick in
                let clamped = min(max(tick, range.lowerBound), range.upperBound)
                let t = CGFloat(clamped - range.lowerBound) / span
                return horizontalInset + t * usableWidth
            }

            let tickForX: (CGFloat) -> Int = { x in
                let norm = min(1, max(0, (x - horizontalInset) / usableWidth))
                let raw = Double(range.lowerBound) + Double(norm) * Double(range.upperBound - range.lowerBound)
                return min(max(Int(raw.rounded()), range.lowerBound), range.upperBound)
            }

            let selectedX = xForTick(activeTick)
            let effectivePointerX = hoverX ?? selectedX

            ZStack(alignment: .topLeading) {
                // High-density vector ticks + integrated amber selection tick (no overlay dot)
                RulerWaveCanvas(
                    range: range,
                    majorStep: majorStep,
                    midStep: midStep,
                    recommendedValue: recommendedValue,
                    activeTick: activeTick,
                    selectionColor: selectionColor,
                    isDark: colorScheme == .dark,
                    isDisabled: isDisabled,
                    horizontalInset: horizontalInset,
                    trackHeight: trackHeight,
                    pointerX: animatedPointerX > 0 ? animatedPointerX : selectedX,
                    waveStrength: reduceMotion ? 0 : waveStrength
                )
                .frame(height: trackHeight)

                // Scale numbers along major steps (50, 60, 70, 80, 90, 100)
                ZStack(alignment: .leading) {
                    ForEach(majorTicks, id: \.self) { tick in
                        let isSelected = activeTick == tick
                        let isRecommended = recommendedValue == tick
                        Text("\(tick)\(unit)")
                            .font(.system(size: 9.5, weight: isSelected ? .bold : .medium).monospacedDigit())
                            .foregroundStyle(
                                isSelected
                                    ? selectionColor
                                    : (isRecommended ? PharosColor.textSecondary : PharosColor.textTertiary)
                            )
                            .position(x: xForTick(tick), y: labelHeight / 2)
                    }
                }
                .frame(height: labelHeight)
                .offset(y: trackHeight + 2)

                // Floating live hover/scrub readout pill above wave crest
                if !isDisabled, let previewTick = dragTick ?? (hoverX != nil ? hoveredTick : nil) {
                    let badgeX = min(max(effectivePointerX, 26), width - 26)
                    Text("\(previewTick)\(unit)")
                        .font(.system(size: 10, weight: .bold).monospacedDigit())
                        .foregroundStyle(isDragging ? Color.white : PharosColor.textPrimary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(
                            Capsule(style: .continuous)
                                .fill(isDragging ? selectionColor : PharosColor.surface)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    isDragging ? Color.clear : selectionColor.opacity(0.55),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(color: .black.opacity(0.12), radius: 4, y: 2)
                        .position(x: badgeX, y: -6)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let loc):
                    let clampedX = min(max(loc.x, horizontalInset), width - horizontalInset)
                    let tick = tickForX(clampedX)
                    hoverX = clampedX
                    hoveredTick = tick
                    if reduceMotion {
                        animatedPointerX = clampedX
                        waveStrength = 0
                    } else {
                        withAnimation(.interactiveSpring(response: 0.16, dampingFraction: 0.86)) {
                            animatedPointerX = clampedX
                            waveStrength = 1.0
                        }
                    }
                case .ended:
                    hoverX = nil
                    hoveredTick = nil
                    if !isDragging {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.74)) {
                            waveStrength = 0.0
                        }
                    }
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        guard !isDisabled else { return }
                        let clampedX = min(max(drag.location.x, horizontalInset), width - horizontalInset)
                        let tick = tickForX(clampedX)

                        if !isDragging {
                            isDragging = true
                            lastHapticTick = activeTick
                        }

                        if tick != dragTick {
                            dragTick = tick
                            onScrubChange?(tick)
                            if lastHapticTick != tick {
                                lastHapticTick = tick
                                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                            }
                        }

                        hoverX = clampedX
                        hoveredTick = tick
                        if reduceMotion {
                            animatedPointerX = clampedX
                        } else {
                            withAnimation(.interactiveSpring(response: 0.12, dampingFraction: 0.88)) {
                                animatedPointerX = clampedX
                                waveStrength = 1.0
                            }
                        }
                    }
                    .onEnded { drag in
                        guard !isDisabled else { return }
                        let clampedX = min(max(drag.location.x, horizontalInset), width - horizontalInset)
                        let finalTick = tickForX(clampedX)
                        isDragging = false
                        dragTick = nil
                        lastHapticTick = nil
                        onScrubChange?(nil)

                        if finalTick != value {
                            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                                value = finalTick
                            }
                        }

                        if hoverX == nil {
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.74)) {
                                waveStrength = 0.0
                            }
                        }
                    }
            )
            .opacity(isDisabled ? 0.52 : 1.0)
        }
        .frame(height: trackHeight + labelHeight + 4)
        .padding(.top, 12)
    }

    private var majorTicks: [Int] {
        stride(from: range.lowerBound, through: range.upperBound, by: majorStep).map { $0 }
    }
}

/// High-density animatable Canvas renderer: draws micro-subdivisions between integer steps
/// and renders the active position directly as an amber/yellow ruler tick without overlay dots.
private struct RulerWaveCanvas: View, Animatable {
    let range: ClosedRange<Int>
    let majorStep: Int
    let midStep: Int
    let recommendedValue: Int?
    let activeTick: Int
    let selectionColor: Color
    let isDark: Bool
    let isDisabled: Bool
    let horizontalInset: CGFloat
    let trackHeight: CGFloat

    var pointerX: CGFloat
    var waveStrength: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(pointerX, waveStrength) }
        set {
            pointerX = newValue.first
            waveStrength = newValue.second
        }
    }

    var body: some View {
        Canvas { context, size in
            let usableWidth = max(1, size.width - horizontalInset * 2)
            let totalSteps = max(1, range.upperBound - range.lowerBound)
            let subdivisions = max(1, min(8, Int((usableWidth / CGFloat(totalSteps) / 4.2).rounded())))
            let totalLines = totalSteps * subdivisions
            let baselineY = trackHeight - 3
            let scale = min(1.0, max(0.72, trackHeight / 42.0))
            let sigma: CGFloat = 26

            // Subtle recessed baseline hairline
            let baseLine = Path(roundedRect: CGRect(x: horizontalInset, y: baselineY - 0.5, width: usableWidth, height: 1), cornerRadius: 0.5)
            context.fill(baseLine, with: .color(Color.primary.opacity(isDark ? 0.12 : 0.08)))

            for idx in 0...totalLines {
                let t = CGFloat(idx) / CGFloat(totalLines)
                let tickX = horizontalInset + t * usableWidth

                let isIntegerTick = (idx % subdivisions == 0)
                let integerVal = range.lowerBound + (idx / subdivisions)
                let isSelected = isIntegerTick && (integerVal == activeTick)

                let baseH: CGFloat
                let baseW: CGFloat
                if isSelected {
                    baseH = 22 * scale
                    baseW = 2.2
                } else if isIntegerTick && (integerVal - range.lowerBound) % majorStep == 0 {
                    baseH = 15 * scale
                    baseW = 1.4
                } else if isIntegerTick && (integerVal - range.lowerBound) % midStep == 0 {
                    baseH = 11 * scale
                    baseW = 1.15
                } else if isIntegerTick {
                    baseH = 8 * scale
                    baseW = 0.95
                } else {
                    baseH = 5.5 * scale
                    baseW = 0.85
                }

                // Gaussian wave crest near cursor
                let dist = abs(pointerX - tickX)
                let wave = waveStrength * exp(-(dist * dist) / (2 * sigma * sigma))

                let waveLift = wave * 2.5 * scale
                let tickH = baseH + wave * (isSelected ? 10.0 : 13.0) * scale
                let tickW = baseW + (isSelected ? 0 : wave * 0.55)

                let color: Color
                if isDisabled {
                    color = isSelected ? Color.secondary.opacity(0.65) : Color.secondary.opacity(0.28)
                } else if isSelected {
                    // Selected tick stands out directly as a clean amber/yellow line integrated in the ruler
                    color = selectionColor
                } else if isIntegerTick, integerVal == recommendedValue {
                    color = selectionColor.opacity(0.35 + wave * 0.40)
                } else {
                    let baseAlpha: Double
                    if !isIntegerTick {
                        baseAlpha = isDark ? 0.17 : 0.14
                    } else if (integerVal - range.lowerBound) % majorStep == 0 {
                        baseAlpha = isDark ? 0.44 : 0.40
                    } else {
                        baseAlpha = isDark ? 0.27 : 0.23
                    }
                    color = Color.primary.opacity(min(0.92, baseAlpha + wave * 0.48))
                }

                let rect = CGRect(
                    x: tickX - tickW / 2,
                    y: baselineY - tickH - waveLift,
                    width: tickW,
                    height: tickH
                )
                context.fill(Path(roundedRect: rect, cornerRadius: tickW / 2), with: .color(color))
            }
        }
    }
}
