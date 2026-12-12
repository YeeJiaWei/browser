import Foundation

struct AgentLoadOutcome: Equatable {
    let url: URL?
    let title: String
    let timedOut: Bool
}
