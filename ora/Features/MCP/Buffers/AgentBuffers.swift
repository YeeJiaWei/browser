import Foundation

@MainActor
final class AgentBuffers {
    static let shared = AgentBuffers()

    static let knownTypes: Set<String> = ["console", "request", "response", "failed", "resource"]

    private var console: [Int: ConsoleBuffer] = [:]
    private var network: [Int: NetworkBuffer] = [:]

    // Routes one message from a tab's page hooks to its console or network buffer.
    func record(_ body: Any, tabID: Int) {
        guard let message = body as? [String: Any],
              let type = message["type"] as? String, Self.knownTypes.contains(type)
        else {
            return
        }
        if type == "console" {
            console[tabID, default: ConsoleBuffer()].apply(message)
        } else {
            network[tabID, default: NetworkBuffer()].apply(message)
        }
    }

    // Returns the console entries of a tab, oldest first.
    func consoleEntries(_ tabID: Int) -> [ConsoleEntry] {
        console[tabID]?.entries ?? []
    }

    // Returns the network entries of a tab, oldest first.
    func networkEntries(_ tabID: Int) -> [NetworkEntry] {
        network[tabID]?.entries ?? []
    }

    // Empties the console buffer of a tab.
    func clearConsole(_ tabID: Int) {
        console[tabID] = nil
    }

    // Empties the network buffer of a tab.
    func clearNetwork(_ tabID: Int) {
        network[tabID] = nil
    }

    // Drops both buffers of a tab the agent no longer uses.
    func removeTab(_ tabID: Int) {
        clearConsole(tabID)
        clearNetwork(tabID)
    }
}
