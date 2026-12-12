import Foundation

@MainActor
enum InputProbe {
    // Clears the page's record of input events and tells whether a text field has focus.
    static func arm(_ page: AgentPage) async throws -> Bool {
        let state = try await AgentScripts.run("input_probe", arguments: ["reset": true, "type": ""], on: page)
        return (state as? [String: Any])?["editable"] as? Bool ?? false
    }

    // Waits until the page received `count` events of a type; returns whether it did and the last isTrusted.
    static func wait(
        _ page: AgentPage,
        type: String,
        count: Int = 1,
        timeout: TimeInterval = 1
    ) async -> (seen: Bool, trusted: Bool?) {
        let deadline = Date().addingTimeInterval(timeout)
        var trusted: Bool?
        while true {
            let value = try? await AgentScripts.run("input_probe", arguments: ["type": type], on: page)
            let state = value as? [String: Any]
            let seen = (state?["count"] as? Int ?? 0) >= count
            trusted = state?["trusted"] as? Bool
            if seen { return (true, trusted) }
            if Date() >= deadline { return (false, trusted) }
            try? await Task.sleep(nanoseconds: 30_000_000)
        }
    }

    // Dispatches script events for an action the native event did not deliver.
    static func fallback(_ page: AgentPage, _ arguments: [String: Any], modifiers: KeyModifiers = []) async throws {
        var all = arguments
        all["alt"] = modifiers.contains(.alt)
        all["ctrl"] = modifiers.contains(.ctrl)
        all["meta"] = modifiers.contains(.meta)
        all["shift"] = modifiers.contains(.shift)
        _ = try await AgentScripts.run("input_fallback", arguments: all, on: page)
    }
}
