import AppKit
import QuartzCore

final class AgentCursorOverlay: NSView {
    static let glideDuration: TimeInterval = 0.35

    private let pointer = CALayer()
    private let arrow = CAShapeLayer()
    private let badge = CALayer()
    private let label = CATextLayer()
    private let accent = NSColor.systemPurple

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        autoresizingMask = [.width, .height]
        setAccessibilityElement(false)
        buildLayers()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var isPointerVisible: Bool {
        pointer.opacity > 0
    }

    // Lets every mouse event pass through to the page.
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    // Sets the session name shown next to the pointer.
    func setLabel(_ text: String) {
        label.string = text
        let font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        let width = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        badge.frame = CGRect(x: 14, y: 18, width: width + 12, height: 18)
        label.frame = CGRect(x: 6, y: 2, width: width, height: 14)
        CATransaction.commit()
    }

    // Puts the pointer tip at a point of the view (top-left origin) without animation.
    func place(at point: CGPoint) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pointer.position = layerPoint(point)
        CATransaction.commit()
    }

    // Moves the pointer tip to a point of the view (top-left origin) along a short eased glide.
    func glide(to point: CGPoint) {
        let target = layerPoint(point)
        let animation = CABasicAnimation(keyPath: "position")
        animation.fromValue = pointer.presentation()?.position ?? pointer.position
        animation.toValue = target
        animation.duration = Self.glideDuration
        animation.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pointer.position = target
        CATransaction.commit()
        pointer.add(animation, forKey: "glide")
    }

    // Shows or hides the pointer with a short fade.
    func setVisible(_ visible: Bool, duration: TimeInterval) {
        let animation = CABasicAnimation(keyPath: "opacity")
        animation.fromValue = pointer.presentation()?.opacity ?? pointer.opacity
        animation.toValue = visible ? 1 : 0
        animation.duration = duration
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pointer.opacity = visible ? 1 : 0
        CATransaction.commit()
        pointer.add(animation, forKey: "fade")
    }

    // Plays a short expanding ring at the pointer tip.
    func ripple() {
        let ring = CAShapeLayer()
        ring.path = CGPath(ellipseIn: CGRect(x: -14, y: -14, width: 28, height: 28), transform: nil)
        ring.fillColor = accent.withAlphaComponent(0.25).cgColor
        ring.strokeColor = accent.cgColor
        ring.lineWidth = 2
        ring.opacity = 0
        pointer.insertSublayer(ring, below: arrow)
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.3
        scale.toValue = 1.6
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0.9
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 0.45
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        CATransaction.begin()
        CATransaction.setCompletionBlock { ring.removeFromSuperlayer() }
        ring.add(group, forKey: "ripple")
        CATransaction.commit()
    }

    // Keeps the text sharp on the window's screen.
    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        label.contentsScale = window?.backingScaleFactor ?? 2
    }

    // Converts a top-left point of the view to the bottom-left coordinates of its layer.
    private func layerPoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x, y: bounds.height - point.y)
    }

    // Builds the arrow, the name badge and their container.
    private func buildLayers() {
        pointer.isGeometryFlipped = true
        pointer.bounds = .zero
        pointer.opacity = 0
        let path = CGMutablePath()
        path.addLines(between: [
            CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 17), CGPoint(x: 4.5, y: 13), CGPoint(x: 7.5, y: 20),
            CGPoint(x: 10, y: 19), CGPoint(x: 7, y: 12.5), CGPoint(x: 13, y: 12.5)
        ])
        path.closeSubpath()
        arrow.path = path
        arrow.fillColor = accent.cgColor
        arrow.strokeColor = NSColor.white.cgColor
        arrow.lineWidth = 1.5
        arrow.lineJoin = .round
        arrow.shadowOpacity = 0.35
        arrow.shadowRadius = 2
        arrow.shadowOffset = CGSize(width: 0, height: 1)
        badge.backgroundColor = accent.cgColor
        badge.cornerRadius = 6
        label.font = NSFont.systemFont(ofSize: 11, weight: .semibold)
        label.fontSize = 11
        label.foregroundColor = NSColor.white.cgColor
        label.contentsScale = 2
        badge.addSublayer(label)
        pointer.addSublayer(badge)
        pointer.addSublayer(arrow)
        layer?.addSublayer(pointer)
    }
}
