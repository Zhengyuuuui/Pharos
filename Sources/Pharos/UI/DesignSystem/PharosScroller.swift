import AppKit
import SwiftUI

// MARK: - Pharos Slim Overlay Scroller

/// An ultra-slim (3.5pt), highly refined custom overlay scroller.
/// Replaces macOS's chunky default vertical scrollers (which can be 15pt+ with dark tracks when
/// an external mouse is connected or System Settings enforces 'Always show scroll bars').
/// Eliminates visual noise while providing an elegant, non-intrusive indicator that gently brightens on hover.
public class PharosSlimScroller: NSScroller {
    fileprivate var axis: Axis { .vertical }

    override public class var isCompatibleWithOverlayScrollers: Bool { true }

    override public var scrollerStyle: NSScroller.Style {
        get { .overlay }
        set { super.scrollerStyle = .overlay }
    }

    override public class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat {
        // Return 0 so even if the system queries legacy width, it never reserves a thick gutter
        0
    }

    override public func drawKnob() {
        let knobRect = self.rect(for: .knob)
        guard knobRect.width > 0, knobRect.height > 0 else { return }

        let thickness: CGFloat = 3.5
        let inset: CGFloat = 2
        let pillRect: NSRect
        switch axis {
        case .horizontal:
            pillRect = NSRect(x: knobRect.minX + inset, y: knobRect.midY - thickness / 2,
                              width: max(1, knobRect.width - 2 * inset), height: thickness)
        case .vertical:
            pillRect = NSRect(x: bounds.width - thickness - inset, y: knobRect.minY + inset,
                              width: thickness, height: max(18, knobRect.height - 2 * inset))
        }
        let path = NSBezierPath(roundedRect: pillRect, xRadius: thickness / 2, yRadius: thickness / 2)

        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let isHighlighted = (hitPart != .noPart)
        let alpha: CGFloat = isDark
            ? (isHighlighted ? 0.60 : 0.35)
            : (isHighlighted ? 0.45 : 0.25)

        let color = (isDark ? NSColor.white : NSColor.black).withAlphaComponent(alpha)
        color.setFill()
        path.fill()
    }

    override public func drawKnobSlot(in rect: NSRect, highlight: Bool) {
        // Keep track gutter 100% transparent: zero gray bar noise
    }
}

private final class PharosSlimHorizontalScroller: PharosSlimScroller {
    override fileprivate var axis: Axis { .horizontal }

    override class func scrollerWidth(for controlSize: NSControl.ControlSize, scrollerStyle: NSScroller.Style) -> CGFloat {
        // The thumb is thin, but AppKit needs a nonzero drag target in the overlay lane.
        NSScroller.scrollerWidth(for: controlSize, scrollerStyle: .overlay)
    }
}

// MARK: - Attachers for SwiftUI

public struct PharosSlimScrollerAttacher: NSViewRepresentable {
    private let axis: Axis

    public init(axis: Axis = .vertical) {
        self.axis = axis
    }

    public func makeNSView(context: Context) -> PharosSlimScrollerNSView {
        let view = PharosSlimScrollerNSView()
        view.axis = axis
        return view
    }

    public func updateNSView(_ nsView: PharosSlimScrollerNSView, context: Context) {
        nsView.attach()
    }
}

public final class PharosSlimScrollerNSView: NSView {
    fileprivate var axis: Axis = .vertical

    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        attach()
    }

    override public func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        attach()
    }

    public func attach() {
        guard let sv = enclosingScrollView else { return }
        switch axis {
        case .horizontal:
            guard sv.hasHorizontalScroller, !(sv.horizontalScroller is PharosSlimHorizontalScroller) else { return }
            let height = PharosSlimHorizontalScroller.scrollerWidth(for: .regular, scrollerStyle: .overlay)
            let frame = NSRect(x: 0, y: 0, width: max(sv.bounds.width, 2 * height), height: height)
            sv.horizontalScroller = PharosSlimHorizontalScroller(frame: frame)
        case .vertical:
            guard !(sv.verticalScroller is PharosSlimScroller) else { return }
            sv.verticalScroller = PharosSlimScroller()
        }
        sv.scrollerStyle = .overlay
        sv.autohidesScrollers = true
    }

    override public func hitTest(_ point: NSPoint) -> NSView? { nil }
}

public struct PharosHiddenScrollerAttacher: NSViewRepresentable {
    public init() {}

    public func makeNSView(context: Context) -> PharosHiddenScrollerNSView {
        PharosHiddenScrollerNSView()
    }

    public func updateNSView(_ nsView: PharosHiddenScrollerNSView, context: Context) {
        nsView.apply()
    }
}

public final class PharosHiddenScrollerNSView: NSView {
    override public func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        apply()
    }

    override public func viewDidMoveToSuperview() {
        super.viewDidMoveToSuperview()
        apply()
    }

    public func apply() {
        guard let sv = enclosingScrollView else { return }
        sv.hasVerticalScroller = false
        sv.hasHorizontalScroller = false
        sv.verticalScroller = nil
        sv.horizontalScroller = nil
    }

    override public func hitTest(_ point: NSPoint) -> NSView? { nil }
}

// MARK: - View Modifiers

extension View {
    /// Replaces the default scroller on the given axis with an ultra-slim (3.5pt),
    /// non-intrusive overlay pill that eliminates visual noise across the UI.
    public func pharosSlimScroller(_ axis: Axis = .vertical) -> some View {
        background(PharosSlimScrollerAttacher(axis: axis))
    }

    /// Enforces completely hidden scrollbars on containers intended to be borderless and clean (e.g. sidebar),
    /// preventing macOS "Always show scroll bars" from forcing a thick vertical bar.
    public func pharosHiddenScroller() -> some View {
        background(PharosHiddenScrollerAttacher())
    }
}

// MARK: - Compatibility Aliases

public typealias SlimPopoverScroller = PharosSlimScroller
public typealias SlimScrollerAttacher = PharosSlimScrollerAttacher
