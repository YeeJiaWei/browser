import Foundation

enum FindResolver {
    typealias ModelClient = (String, [FindCandidate]) async throws -> [FindMatch]

    static let modelNotice = "Matched by description with the haiku model."

    // Runs the find tool in a mode: the text match, the model match, or the text match first and the model after.
    static func resolve(
        query: String, mode: FindMode,
        textSearch: () async throws -> String,
        candidates: () async throws -> [FindCandidate],
        model: ModelClient
    ) async throws -> String {
        let none = "No element matches \"\(query)\"."
        if mode != .model {
            let text = try await textSearch()
            if !text.isEmpty { return text }
            if mode == .text { return none }
        }
        do {
            return try await modelResult(query: query, candidates: candidates, model: model) ?? none
        } catch let failure as FindModelFailure {
            let reason = "The description match was not available: \(failure.plainReason)."
            if mode == .model { throw AgentError(reason) }
            return none + "\n" + reason
        }
    }

    // Asks the model and formats its valid matches, or returns nil when none fit.
    private static func modelResult(
        query: String, candidates: () async throws -> [FindCandidate], model: ModelClient
    ) async throws -> String? {
        let list = try await candidates()
        guard !list.isEmpty else { return nil }
        let kept = FindValidator.validate(try await model(query, list), candidates: list)
        guard !kept.isEmpty else { return nil }
        return (kept.map(\.resultLine) + [modelNotice]).joined(separator: "\n")
    }
}
