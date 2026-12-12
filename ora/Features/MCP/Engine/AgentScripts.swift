import Foundation

@MainActor
enum AgentScripts {
    private static var cache: [String: String] = [:]

    // Returns the source of a script in WebScripts/mcp, read once from the app bundle.
    static func source(_ name: String) throws -> String {
        if let cached = cache[name] { return cached }
        guard let url = Bundle.main.url(forResource: name, withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8)
        else {
            throw AgentError("Ora is missing its page script \(name).js.")
        }
        cache[name] = source
        return source
    }

    // Runs a `function (args, cmcp)` script with the shared prelude in the isolated world.
    static func run(_ name: String, arguments: [String: Any], on page: AgentPage) async throws -> Any? {
        let body = """
        const args = JSON.parse(argsJSON);
        const cmcp = (\(try source("prelude")))();
        return (\(try source(name)))(args, cmcp);
        """
        return try await page.callAsync(body, arguments: ["argsJSON": try json(arguments)], in: .isolated)
    }

    // Returns the text a page script produced, or a fallback when it produced nothing.
    static func text(_ value: Any?, empty: String) -> String {
        switch value {
        case let string as String: string.isEmpty ? empty : string
        case nil: empty
        case let other?: (try? json(other)) ?? "\(other)"
        }
    }

    // Serializes a JSON value (a fragment is allowed) to a compact string.
    static func json(_ value: Any) throws -> String {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.fragmentsAllowed, .sortedKeys])
        return String(data: data, encoding: .utf8) ?? "null"
    }
}
