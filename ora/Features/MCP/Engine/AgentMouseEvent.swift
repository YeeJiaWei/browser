import Foundation

struct AgentMouseEvent {
    enum Phase {
        case move
        case down
        case drag
        case up
    }

    let phase: Phase
    let point: CGPoint
    var clickCount = 0
    var modifiers = KeyModifiers()
}
