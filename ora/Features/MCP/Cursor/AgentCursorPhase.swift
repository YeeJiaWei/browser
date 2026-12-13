import Foundation

enum AgentCursorPhase: Equatable {
    case active
    case dimmed
    case hidden

    static let activeDuration: TimeInterval = 3
    static let hideDelay: TimeInterval = 60
    static let dimmedOpacity: Float = 0.35

    // Returns the phase of a cursor a number of seconds after its tab's last action.
    static func phase(secondsSinceAction seconds: TimeInterval) -> AgentCursorPhase {
        if seconds < activeDuration { return .active }
        return seconds < hideDelay ? .dimmed : .hidden
    }

    // Returns the seconds left until the phase changes, or nil when the cursor is hidden.
    static func secondsUntilChange(afterSeconds seconds: TimeInterval) -> TimeInterval? {
        switch phase(secondsSinceAction: seconds) {
        case .active: activeDuration - seconds
        case .dimmed: hideDelay - seconds
        case .hidden: nil
        }
    }

    var opacity: Float {
        switch self {
        case .active: 1
        case .dimmed: Self.dimmedOpacity
        case .hidden: 0
        }
    }
}
