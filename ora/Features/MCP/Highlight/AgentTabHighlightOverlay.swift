import AppKit

final class AgentTabHighlightOverlay: NSView {
    static let lineWidth: CGFloat = 2
    static let glowRadius: CGFloat = 8

    private let color: NSColor

    init(frame frameRect: NSRect, color: NSColor) {
        self.color = color
        super.init(frame: frameRect)
        wantsLayer = true
        autoresizingMask = [.width, .height]
        alphaValue = 0
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Lets every mouse event pass through to the page.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    // Fades the border to an opacity.
    func setOpacity(_ opacity: Float, duration: TimeInterval) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            animator().alphaValue = CGFloat(opacity)
        }
    }

    // Draws a line along the inner edge and a soft glow inside it.
    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current else { return }
        context.saveGraphicsState()
        NSBezierPath(rect: bounds).addClip()
        let frame = NSBezierPath(rect: bounds.insetBy(dx: -40, dy: -40))
        frame.append(NSBezierPath(rect: bounds.insetBy(dx: Self.lineWidth, dy: Self.lineWidth)))
        frame.windingRule = .evenOdd
        let shadow = NSShadow()
        shadow.shadowBlurRadius = Self.glowRadius
        shadow.shadowOffset = .zero
        shadow.shadowColor = color.withAlphaComponent(0.7)
        shadow.set()
        color.setFill()
        frame.fill()
        context.restoreGraphicsState()
    }
}
