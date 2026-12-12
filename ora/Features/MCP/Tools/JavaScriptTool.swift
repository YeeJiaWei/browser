import Foundation

@MainActor
enum JavaScriptTool {
    private static let show = """
    const __oraShow = (value) => {
        if (value === undefined) return 'undefined';
        try {
            const text = JSON.stringify(value, null, 2);
            return text === undefined ? 'undefined' : text;
        } catch (error) {
            return String(value);
        }
    };
    """

    // Tool `javascript`: runs code in the page world and returns the last expression as JSON.
    static func javascript(_ context: ToolContext) async throws -> [ToolContent] {
        guard let code = context.arguments.string("code") else { throw AgentError("code is required.") }
        let page = try await PageTools.ownedPage(context).page
        do {
            return try await [.text(run(code, on: page))]
        } catch let error as AgentError {
            throw AgentError("The code threw: \(error.message)")
        }
    }

    // Runs code as one expression when it parses as one, else as statements (eval gives their last value).
    static func run(_ code: String, on page: AgentPage) async throws -> String {
        let expression = trimmedExpression(code)
        if await parses("async () => (\n\(expression)\n)", on: page) {
            return try await call("return __oraShow(await (\n\(expression)\n));", code: code, on: page)
        }
        let statements = "return __oraShow(await (async () => {\n\(code)\n})());"
        guard await parses("async () => {\n\(code)\n}", on: page), !code.contains("await") else {
            return try await call(statements, code: code, on: page)
        }
        do {
            return try await call("return __oraShow(await (0, eval)(code));", code: code, on: page)
        } catch let error as AgentError where isEvalBlocked(error) {
            return try await call(statements, code: code, on: page)
        }
    }

    // Tells whether the page's Content Security Policy refused eval before the code ran.
    private static func isEvalBlocked(_ error: AgentError) -> Bool {
        error.message.contains("EvalError") || error.message.contains("unsafe-eval")
    }

    // Drops trailing whitespace and semicolons so the code fits inside parentheses.
    static func trimmedExpression(_ code: String) -> String {
        var text = code.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix(";") {
            text = String(text.dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return text
    }

    // Tells whether a function source compiles, without running it, in the isolated world.
    private static func parses(_ function: String, on page: AgentPage) async -> Bool {
        (try? await page.callAsync("return true;\n\(function);", arguments: [:], in: .isolated)) != nil
    }

    // Runs one body in the page world and returns the text it shows.
    private static func call(_ body: String, code: String, on page: AgentPage) async throws -> String {
        let value = try await page.callAsync("\(show)\n\(body)", arguments: ["code": code], in: .page)
        return value as? String ?? "undefined"
    }
}
