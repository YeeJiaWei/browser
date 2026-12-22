import Foundation

enum BrowserWindowPlacement {
    static let defaultSize = CGSize(width: 1440, height: 900)
    static let minimumContentSize = CGSize(width: 500, height: 360)
    static let titleBarHeight: CGFloat = 32
    private static let step: CGFloat = 24
    private static let maximumSteps = 40

    // Tells whether a frame is larger than the smallest window Ora allows.
    static func isWorthKeeping(_ frame: CGRect) -> Bool {
        guard frame.width >= minimumContentSize.width, frame.height >= minimumContentSize.height else { return false }
        return frame.width > minimumContentSize.width || frame.height > minimumContentSize.height + titleBarHeight
    }

    // Returns the frame of a new window: the saved or default one, moved off the windows it would cover.
    static func frame(saved: CGRect?, others: [CGRect], screens: [CGRect]) -> CGRect {
        let kept = saved.flatMap { isWorthKeeping($0) ? $0 : nil }
        guard let mainScreen = screens.first else { return kept ?? CGRect(origin: .zero, size: defaultSize) }
        let wanted = kept ?? centered(defaultSize, in: mainScreen)
        let screen = screens.filter { overlap(wanted, $0) > 0 }
            .max { overlap(wanted, $0) < overlap(wanted, $1) } ?? mainScreen
        return firstFree(from: fitted(wanted, in: screen), others: others, screen: screen)
    }

    // Steps down and right, then from the top left corner, until no other window is exactly covered.
    private static func firstFree(from base: CGRect, others: [CGRect], screen: CGRect) -> CGRect {
        let corner = CGRect(origin: CGPoint(x: screen.minX, y: screen.maxY - base.height), size: base.size)
        let steps = (0 ... maximumSteps).map { CGFloat($0) * step }
        let free = [base, corner]
            .flatMap { start in steps.map { start.offsetBy(dx: $0, dy: -$0) } }
            .filter { candidate in !others.contains { covers(candidate, $0) } }
        return free.first(where: screen.contains) ?? free.first ?? base
    }

    // Shrinks and moves a frame so all of it is on the screen.
    private static func fitted(_ frame: CGRect, in screen: CGRect) -> CGRect {
        let width = min(frame.width, screen.width)
        let height = min(frame.height, screen.height)
        return CGRect(
            x: min(max(frame.minX, screen.minX), screen.maxX - width),
            y: min(max(frame.minY, screen.minY), screen.maxY - height),
            width: width,
            height: height
        )
    }

    // Returns a frame of this size in the middle of the screen.
    private static func centered(_ size: CGSize, in screen: CGRect) -> CGRect {
        CGRect(
            x: screen.midX - size.width / 2,
            y: screen.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }

    // Returns the area that a frame and a screen share.
    private static func overlap(_ frame: CGRect, _ screen: CGRect) -> CGFloat {
        let shared = frame.intersection(screen)
        return shared.isNull ? 0 : shared.width * shared.height
    }

    // Tells whether two windows start at nearly the same top left corner.
    private static func covers(_ lhs: CGRect, _ rhs: CGRect) -> Bool {
        abs(lhs.minX - rhs.minX) < step / 2 && abs(lhs.maxY - rhs.maxY) < step / 2
    }
}
