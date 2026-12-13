import Foundation

enum AgentHighlightOpacity {
    nonisolated static let restingOpacity: Float = 0.45

    // Returns the border opacity: none when the session ended, full for 3 s after an action, resting otherwise.
    nonisolated static func value(isSessionLive: Bool, secondsSinceAction: TimeInterval?) -> Float {
        guard isSessionLive else { return 0 }
        guard let seconds = secondsSinceAction, seconds < AgentCursorPhase.activeDuration else { return restingOpacity }
        return 1
    }
}
