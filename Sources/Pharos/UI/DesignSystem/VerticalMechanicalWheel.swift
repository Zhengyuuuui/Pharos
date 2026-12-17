import AppKit
import SwiftUI

/// Compact vertical clock-drum / cylindrical mechanical wheel picker.
/// Supports smooth trackpad/mouse-wheel scrolling, vertical dragging, +/- edge tapping,
/// cylindrical 3D falloff, rolling micro-ticks, and trackpad haptic detents.
struct VerticalMechanicalWheel: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    var majorStep: Int = 5
    var unit: String = ""
    var accentColor: Color = PharosColor.accent
    var isDisabled: Bool = false
    var wheelWidth: CGFloat = 82
    var wheelHeight: CGFloat = 44
    var onScrubChange: ((Int?) -> Void)? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    @State private var isHovering: Bool = false
    @State private var isDragging: Bool = false
    @State private var continuousIndex: Double = 0
    @State private var dragStartIndex: Double? = nil
    @State private var lastHapticTick: Int? = nil
    @State private var scrollCommitTask: Task<Void, Never>? = nil

    private var isCompact: Bool { wheelHeight <= 42 }
    private var rowPitch: CGFloat { max(13.5, wheelHeight * 0.35) }
    private var outerCornerRadius: CGFloat { isCompact ? 8 : 10 }

    private var effectiveStep: Int { max(1, step) }

    private var maxIndex: Int {
        max(0, (range.upperBound - range.lowerBound) / effectiveStep)
    }

    private var displayedContinuousIndex: Double {
        (isDragging || dragStartIndex != nil || scrollCommitTask != nil) ? continuousIndex : index(for: value)
    }

    var body: some View {
        let centerIdx = displayedContinuousIndex
        let centerFontSize: CGFloat = isCompact ? 11.5 : 12.5
        let sideFontSize: CGFloat = isCompact ? 9.5 : 10.5
        let bandHeight: CGFloat = max(16, wheelHeight * 0.42)
        let edgePad: CGFloat = isCompact ? 5 : 7
        let leftSlotWidth: CGFloat = isCompact ? 9 : 11
        let rightSlotWidth: CGFloat = isCompact ? 6 : 8

        ZStack {
            // Recessed cylindrical drum well
            RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.045))

            // Subtle central selection window band
            RoundedRectangle(cornerRadius: isCompact ? 5 : 6, style: .continuous)
                .fill(accentColor.opacity(isHovering || isDragging ? 0.13 : 0.08))
                .frame(height: bandHeight)
                .padding(.horizontal, isCompact ? 3 : 4)

            // Rolling numbers + side mechanical ticks
            ZStack {
                ForEach(visibleIndices(around: centerIdx), id: \.self) { idx in
                    let tick = tickValue(at: idx)
                    let delta = Double(idx) - centerIdx
                    let absDelta = abs(delta)
                    let scale = max(0.72, 1.0 - absDelta * 0.18)
                    let opacity = max(0.0, 1.0 - absDelta * 0.50)
                    let isCenter = absDelta < 0.45
                    let isMajor = (tick - range.lowerBound) % max(effectiveStep, majorStep) == 0
                    let tickLen: CGFloat = isCompact
                        ? (isCenter ? 7 : (isMajor ? 5 : 3.5))
                        : (isCenter ? 9 : (isMajor ? 6.5 : 4))

                    HStack(spacing: 0) {
                        // Left edge mechanical drum tick
                        Capsule(style: .continuous)
                            .fill(isCenter ? accentColor : Color.primary.opacity(isMajor ? 0.35 : 0.20))
                            .frame(width: tickLen, height: isCenter ? 1.6 : 1.0)
                            .frame(width: leftSlotWidth, alignment: .leading)

                        Spacer(minLength: 2)

                        Text("\(tick)\(unit)")
                            .font(.system(size: isCenter ? centerFontSize : sideFontSize, weight: isCenter ? .bold : .medium).monospacedDigit())
                            .foregroundStyle(isCenter ? accentColor : PharosColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Spacer(minLength: 2)

                        // Right balancing micro-tick
                        Capsule(style: .continuous)
                            .fill(isCenter ? accentColor.opacity(0.8) : Color.clear)
                            .frame(width: isCompact ? 4.5 : 5.5, height: 1.4)
                            .frame(width: rightSlotWidth, alignment: .trailing)
                    }
                    .padding(.horizontal, edgePad)
                    .scaleEffect(scale)
                    .opacity(opacity)
                    .rotation3DEffect(
                        reduceMotion ? .zero : .degrees(-delta * 26),
                        axis: (x: 1, y: 0, z: 0),
                        perspective: 0.65
                    )
                    .offset(y: CGFloat(delta) * rowPitch)
                }
            }
            .frame(width: wheelWidth, height: wheelHeight)
            .clipped()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: isCompact ? 0.18 : 0.22),
                        .init(color: .black, location: isCompact ? 0.82 : 0.78),
                        .init(color: .clear, location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            // AppKit scroll-wheel interceptor so scrolling the drum doesn't scroll the outer page
            if !isDisabled {
                WheelScrollInterceptor(
                    onScrollDelta: { deltaY, ended in
                        handleScrollDelta(deltaY: deltaY, ended: ended)
                    }
                )
            }
        }
        .frame(width: wheelWidth, height: wheelHeight)
        .overlay(
            RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous)
                .strokeBorder(
                    isHovering || isDragging
                        ? accentColor.opacity(0.45)
                        : PharosColor.separator.opacity(0.42),
                    lineWidth: isHovering || isDragging ? 0.85 : 0.5
                )
        )
        .contentShape(RoundedRectangle(cornerRadius: outerCornerRadius, style: .continuous))
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { drag in
                    guard !isDisabled else { return }
                    if dragStartIndex == nil {
                        let startIdx = index(for: value)
                        dragStartIndex = startIdx
                        continuousIndex = startIdx
                        lastHapticTick = clampTick(value)
                        isDragging = true
                    }
                    guard let base = dragStartIndex else { return }
                    let next = clampContinuousIndex(base - Double(drag.translation.height) / Double(rowPitch))
                    continuousIndex = next
                    let snappedVal = tickValue(at: clampIndex(Int(next.rounded())))
                    onScrubChange?(snappedVal)
                    if lastHapticTick != snappedVal {
                        lastHapticTick = snappedVal
                        NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    }
                }
                .onEnded { drag in
                    guard !isDisabled else { return }
                    let finalIdx: Int
                    if abs(drag.translation.height) < 3 {
                        let baseIdx = clampIndex(Int(index(for: value).rounded()))
                        if drag.location.y < wheelHeight * 0.34 {
                            finalIdx = clampIndex(baseIdx - 1)
                        } else if drag.location.y > wheelHeight * 0.66 {
                            finalIdx = clampIndex(baseIdx + 1)
                        } else {
                            finalIdx = baseIdx
                        }
                    } else {
                        finalIdx = clampIndex(Int(continuousIndex.rounded()))
                    }

                    dragStartIndex = nil
                    isDragging = false
                    lastHapticTick = nil
                    onScrubChange?(nil)
                    commitIndex(finalIdx)
                }
        )
        .opacity(isDisabled ? 0.50 : 1.0)
        .onAppear {
            continuousIndex = index(for: value)
        }
        .onValueChange(of: value) { newValue in
            if !isDragging && scrollCommitTask == nil {
                withAnimation(.spring(response: 0.24, dampingFraction: 0.82)) {
                    continuousIndex = index(for: newValue)
                }
            }
        }
        .onValueChange(of: range) { _ in
            if !isDragging && scrollCommitTask == nil {
                continuousIndex = index(for: value)
            }
        }
        .onDisappear {
            if isDragging || dragStartIndex != nil || scrollCommitTask != nil {
                let pendingVal = tickValue(at: clampIndex(Int(continuousIndex.rounded())))
                scrollCommitTask?.cancel()
                scrollCommitTask = nil
                dragStartIndex = nil
                isDragging = false
                lastHapticTick = nil
                onScrubChange?(nil)
                if pendingVal != value {
                    value = pendingVal
                }
            }
        }
    }

    private func visibleIndices(around centerIdx: Double) -> [Int] {
        let low = clampIndex(Int(floor(centerIdx)) - 2)
        let high = clampIndex(Int(ceil(centerIdx)) + 2)
        guard low <= high else { return [clampIndex(Int(centerIdx.rounded()))] }
        return Array(low...high)
    }

    private func handleScrollDelta(deltaY: CGFloat, ended: Bool) {
        if scrollCommitTask == nil && !isDragging {
            continuousIndex = index(for: value)
            lastHapticTick = clampTick(value)
        }

        if deltaY != 0 {
            let next = clampContinuousIndex(continuousIndex - Double(deltaY) / Double(rowPitch))
            continuousIndex = next
            let snappedVal = tickValue(at: clampIndex(Int(next.rounded())))
            onScrubChange?(snappedVal)
            if lastHapticTick != snappedVal {
                lastHapticTick = snappedVal
                NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            }
        }

        scrollCommitTask?.cancel()
        if ended {
            let finalIdx = clampIndex(Int(continuousIndex.rounded()))
            scrollCommitTask = nil
            lastHapticTick = nil
            onScrubChange?(nil)
            commitIndex(finalIdx)
        } else {
            // Auto-snap and commit cleanly after momentum or discrete mouse-wheel pause
            scrollCommitTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 160_000_000)
                guard !Task.isCancelled else { return }
                let finalIdx = clampIndex(Int(continuousIndex.rounded()))
                scrollCommitTask = nil
                lastHapticTick = nil
                onScrubChange?(nil)
                commitIndex(finalIdx)
            }
        }
    }

    private func commitIndex(_ idx: Int) {
        let clampedIdx = clampIndex(idx)
        let targetValue = tickValue(at: clampedIdx)
        if targetValue != value {
            NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
            value = targetValue
        }
        withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
            continuousIndex = Double(clampedIdx)
        }
    }

    private func index(for rawValue: Int) -> Double {
        let clamped = clampTick(rawValue)
        return clampContinuousIndex(Double(clamped - range.lowerBound) / Double(effectiveStep))
    }

    private func tickValue(at idx: Int) -> Int {
        clampTick(range.lowerBound + clampIndex(idx) * effectiveStep)
    }

    private func clampIndex(_ idx: Int) -> Int {
        min(max(idx, 0), maxIndex)
    }

    private func clampContinuousIndex(_ idx: Double) -> Double {
        min(max(idx, 0.0), Double(maxIndex))
    }

    private func clampTick(_ t: Int) -> Int {
        min(max(t, range.lowerBound), range.upperBound)
    }
}

// MARK: - AppKit Scroll-Wheel Interceptor

private struct WheelScrollInterceptor: NSViewRepresentable {
    let onScrollDelta: (CGFloat, Bool) -> Void

    func makeNSView(context: Context) -> InterceptorView {
        let view = InterceptorView()
        view.onScrollDelta = onScrollDelta
        return view
    }

    func updateNSView(_ nsView: InterceptorView, context: Context) {
        nsView.onScrollDelta = onScrollDelta
    }

    final class InterceptorView: NSView {
        var onScrollDelta: ((CGFloat, Bool) -> Void)?

        override func scrollWheel(with event: NSEvent) {
            // Only intercept vertical scroll; pass horizontal swipes through
            guard abs(event.scrollingDeltaY) >= abs(event.scrollingDeltaX) else {
                super.scrollWheel(with: event)
                return
            }
            let dy: CGFloat
            if event.hasPreciseScrollingDeltas {
                dy = event.scrollingDeltaY * 0.85
            } else {
                // Discrete notched mouse wheel: normalize 1 notch to 1 tick step
                dy = event.scrollingDeltaY > 0 ? 18.5 : (event.scrollingDeltaY < 0 ? -18.5 : 0)
            }
            let ended = event.phase == .ended || event.phase == .cancelled || event.momentumPhase == .ended
            onScrollDelta?(dy, ended)
        }
    }
}
