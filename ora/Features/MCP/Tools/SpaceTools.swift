import Foundation

@MainActor
enum SpaceTools {
    // Tool `spaces_list`: lists the Spaces with their tab count and the active one.
    static func spacesList(_ context: ToolContext) async throws -> [ToolContent] {
        let browser = try await context.windows.ensure()
        let activeID = browser.tabManager.activeContainer?.id
        let lines = context.registry.containers(browser).map { container in
            spaceLine(container, isActive: container.id == activeID)
        }
        return [.text(lines.isEmpty ? "Ora has no Spaces." : lines.joined(separator: "\n"))]
    }

    // Formats one Space line.
    static func spaceLine(_ container: TabContainer, isActive: Bool) -> String {
        "space_id=\(container.id.uuidString) name=\"\(quoted(container.name))\" emoji=\(container.emoji) "
            + "icon=\"\(quoted(SpaceIconPalette.describe(container)))\" tabs=\(container.tabs.count) active=\(isActive)"
    }

    // Finds a Space by id or by name (without case), or throws the message the agent sees.
    static func resolve(_ wanted: String, in containers: [TabContainer]) throws -> TabContainer {
        let text = wanted.trimmingCharacters(in: .whitespaces)
        if let uuid = UUID(uuidString: text), let match = containers.first(where: { $0.id == uuid }) {
            return match
        }
        let matches = containers.filter { $0.name.compare(text, options: .caseInsensitive) == .orderedSame }
        guard let match = matches.first else {
            throw AgentError("No Space is called \"\(text)\". Call spaces_list.")
        }
        guard matches.count == 1 else {
            throw AgentError("Several Spaces are called \"\(text)\". Pass its space_id from spaces_list.")
        }
        return match
    }

    // Replaces double quotes so a value stays inside its quotes.
    static func quoted(_ text: String) -> String {
        text.replacingOccurrences(of: "\"", with: "'")
    }
}
