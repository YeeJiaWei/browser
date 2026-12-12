import Foundation

@MainActor
struct ToolContext {
    let session: String
    var sessionName = "agent"
    let arguments: ToolArguments
    var registry: AgentTabRegistry = .shared
    var windows: AgentBrowserWindows = .shared
}
