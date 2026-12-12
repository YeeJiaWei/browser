import Foundation

@MainActor
final class AgentCursorState {
    static let shared = AgentCursorState()

    private var positions: [Int: CGPoint] = [:]

    // Returns the last CSS point of a tab's cursor.
    func position(of tabID: Int) -> CGPoint? {
        positions[tabID]
    }

    // Records the CSS point of a tab's cursor.
    func setPosition(_ point: CGPoint, of tabID: Int) {
        positions[tabID] = point
    }

    // Forgets a tab's cursor.
    func remove(_ tabID: Int) {
        positions[tabID] = nil
    }
}
