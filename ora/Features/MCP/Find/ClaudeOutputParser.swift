import Foundation

enum ClaudeOutputParser {
    // Reads the CLI's JSON output (one object, or an array whose last result entry counts) into matches.
    static func parse(_ data: Data, exitStatus: Int32) throws -> [FindMatch] {
        guard let root = try? JSONSerialization.jsonObject(with: data),
              let result = resultObject(root)
        else {
            throw exitStatus == 0 ? FindModelFailure.unusableOutput : FindModelFailure.failed
        }
        if result["is_error"] as? Bool == true {
            let text = (result["result"] as? String)?.lowercased() ?? ""
            throw text.contains("not logged in") || text.contains("/login") ? FindModelFailure.notLoggedIn : .failed
        }
        guard let output = result["structured_output"] as? [String: Any],
              let list = output["matches"] as? [[String: Any]]
        else {
            throw FindModelFailure.unusableOutput
        }
        return list.compactMap { item in
            guard let ref = item["ref"] as? String else { return nil }
            return FindMatch(ref: ref, reason: item["reason"] as? String ?? "")
        }
    }

    // Picks the result object out of a single object or an array of events.
    private static func resultObject(_ root: Any) -> [String: Any]? {
        if let object = root as? [String: Any] { return object["type"] as? String == "result" ? object : nil }
        let events = root as? [[String: Any]] ?? []
        return events.last { $0["type"] as? String == "result" }
    }
}
