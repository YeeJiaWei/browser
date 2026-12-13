import Foundation

@MainActor
enum PageTools {
    static let defaultMaxChars = 50000.0

    // Returns the agent page of a tab this session owns.
    static func ownedPage(_ context: ToolContext) async throws -> (id: Int, tab: Tab, page: AgentPage) {
        let id = try context.arguments.tabID()
        let browser = try await context.windows.ensure()
        let tab = try context.registry.ownedTab(id, session: context.session, in: browser)
        let page = try await context.registry.page(for: tab, in: browser)
        return (id, tab, page)
    }

    // Tool `read_page`: accessibility-style tree with refs.
    static func readPage(_ context: ToolContext) async throws -> [ToolContent] {
        let filter = context.arguments.string("filter") ?? ""
        guard ["", "all", "interactive"].contains(filter) else {
            throw AgentError("filter must be all or interactive.")
        }
        let page = try await ownedPage(context).page
        let arguments: [String: Any] = [
            "filter": filter,
            "depth": min(max(context.arguments.number("depth") ?? 15, 1), 100),
            "ref_id": context.arguments.string("ref_id") ?? NSNull(),
            "max_chars": max(context.arguments.number("max_chars") ?? defaultMaxChars, 100)
        ]
        let value = try await AgentScripts.run("read_page", arguments: arguments, on: page)
        return [.text(AgentScripts.text(value, empty: "The page has no visible elements."))]
    }

    // Tool `find`: elements that match all query words, or that a model picks from a description.
    static func find(_ context: ToolContext) async throws -> [ToolContent] {
        guard let query = context.arguments.string("query"), !query.trimmingCharacters(in: .whitespaces).isEmpty else {
            throw AgentError("query is required.")
        }
        let modeName = context.arguments.string("mode") ?? "auto"
        guard let mode = FindMode(rawValue: modeName) else {
            throw AgentError("mode must be auto, text or model.")
        }
        let page = try await ownedPage(context).page
        let text = try await FindResolver.resolve(
            query: query, mode: mode,
            textSearch: {
                let value = try await AgentScripts.run("find", arguments: ["query": query, "limit": 20], on: page)
                return AgentScripts.text(value, empty: "")
            },
            candidates: {
                let value = try await AgentScripts.run("candidates", arguments: [:], on: page)
                return try FindCandidate.decodeList(AgentScripts.text(value, empty: "[]"))
            },
            model: ClaudeFindModel.match
        )
        return [.text(text)]
    }

    // Tool `get_page_text`: the main text of the page.
    static func getPageText(_ context: ToolContext) async throws -> [ToolContent] {
        let page = try await ownedPage(context).page
        let maxChars = max(context.arguments.number("max_chars") ?? defaultMaxChars, 100)
        let value = try await AgentScripts.run("text", arguments: ["max_chars": maxChars], on: page)
        return [.text(AgentScripts.text(value, empty: "The page has no text."))]
    }

    // Tool `form_input`: sets a form control's value and fires input and change.
    static func formInput(_ context: ToolContext) async throws -> [ToolContent] {
        guard let reference = context.arguments.string("ref") else { throw AgentError("ref is required.") }
        guard let value = context.arguments.values["value"] else { throw AgentError("value is required.") }
        let owned = try await ownedPage(context)
        let page = owned.page
        await showCursorOnRef(reference, owned: owned, context: context)
        let result = try await AgentScripts.run("form_input", arguments: ["ref": reference, "value": value], on: page)
        return [.text(AgentScripts.text(result, empty: "Done."))]
    }

    // Glides the session's cursor to the centre of a ref's element with a ripple; skips an element with no box.
    static func showCursorOnRef(
        _ reference: String, owned: (id: Int, tab: Tab, page: AgentPage), context: ToolContext
    ) async {
        guard let point = try? await ComputerRequest.refPoint(reference, on: owned.page) else { return }
        await ComputerRequest.showCursor(
            context: context, tabID: owned.id, tab: owned.tab, page: owned.page, at: point, click: true
        )
    }
}
