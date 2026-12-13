import Foundation

struct AgentTabGroup: Identifiable, Equatable {
    let id: UUID
    let sessionID: String
    let containerID: UUID
    let label: String
    let colorIndex: Int
    let sequence: Int
    var tabIDs: [UUID]
    var isCollapsed = false
}
