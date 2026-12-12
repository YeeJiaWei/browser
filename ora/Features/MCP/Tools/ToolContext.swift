import Foundation

@MainActor
struct ToolContext {
    let session: String
    let arguments: ToolArguments
    var registry: AgentTabRegistry = .shared
    var windows: AgentBrowserWindows = .shared
}
