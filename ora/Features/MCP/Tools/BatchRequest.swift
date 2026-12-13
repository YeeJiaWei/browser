import Foundation

struct BatchAction {
    let tool: String
    let arguments: [String: Any]
}

struct BatchRequest {
    static let toolName = "browser_batch"
    static let maxActions = 25

    let actions: [BatchAction]
    let stopOnError: Bool

    // Validates the whole batch request before anything runs.
    static func parse(_ arguments: ToolArguments, knownTools: Set<String>) throws -> BatchRequest {
        guard let items = arguments.values["actions"] as? [Any] else {
            throw AgentError("actions is required: an array of {\"tool\", \"arguments\"} items.")
        }
        guard (1 ... maxActions).contains(items.count) else {
            throw AgentError("actions must have 1 to \(maxActions) items, got \(items.count).")
        }
        let actions = try items.enumerated().map { index, item in
            try parseAction(item, number: index + 1, knownTools: knownTools)
        }
        var stopOnError = true
        if let raw = arguments.values["stop_on_error"], !(raw is NSNull) {
            guard let value = arguments.bool("stop_on_error") else {
                throw AgentError("stop_on_error must be a boolean.")
            }
            stopOnError = value
        }
        return BatchRequest(actions: actions, stopOnError: stopOnError)
    }

    // Validates one action item; number is its 1-based position.
    private static func parseAction(_ item: Any, number: Int, knownTools: Set<String>) throws -> BatchAction {
        guard let object = item as? [String: Any] else {
            throw AgentError("Action [\(number)] must be an object with \"tool\" and \"arguments\".")
        }
        guard let tool = object["tool"] as? String, !tool.isEmpty else {
            throw AgentError("Action [\(number)] needs a \"tool\" name.")
        }
        guard tool != toolName else {
            throw AgentError("Action [\(number)] names \(toolName). A batch cannot contain a batch.")
        }
        guard knownTools.contains(tool) else {
            throw AgentError("Action [\(number)] names an unknown tool \"\(tool)\".")
        }
        let raw = object["arguments"]
        if raw == nil || raw is NSNull {
            return BatchAction(tool: tool, arguments: [:])
        }
        guard let values = raw as? [String: Any] else {
            throw AgentError("Action [\(number)] (\(tool)): arguments must be an object.")
        }
        return BatchAction(tool: tool, arguments: values)
    }
}
