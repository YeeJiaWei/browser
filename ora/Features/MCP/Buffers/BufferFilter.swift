import Foundation

enum BufferFilter {
    static let errorLevels: Set<String> = ["error", "exception", "assert"]

    // Filters console entries by error level and an optional case-insensitive regex, newest `limit` kept.
    static func console(_ entries: [ConsoleEntry], pattern: String?, onlyErrors: Bool, limit: Int) throws -> [String] {
        let regex = try pattern.map { pattern in
            do {
                return try NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
            } catch {
                throw AgentError("pattern is not a valid regex: \(error.localizedDescription)")
            }
        }
        let kept = entries
            .filter { !onlyErrors || errorLevels.contains($0.level) }
            .filter { entry in regex.map { matches($0, entry.text) } ?? true }
            .map { "[\($0.level)] \($0.text)" }
        return Array(kept.suffix(limit))
    }

    // Tells whether a regex matches anywhere in a text.
    private static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
    }

    // Filters network entries by a URL substring and formats one line each, newest `limit` kept.
    static func network(_ entries: [NetworkEntry], urlPattern: String?, limit: Int) -> [String] {
        let kept = entries
            .filter { entry in urlPattern.map { entry.url.contains($0) } ?? true }
            .map(line)
        return Array(kept.suffix(limit))
    }

    // Formats one network entry: method, status, type, URL and failure.
    static func line(_ entry: NetworkEntry) -> String {
        let status = entry.status.map(String.init) ?? (entry.finished ? "-" : "pending")
        let kind = entry.kind.isEmpty ? "-" : entry.kind
        let failure = entry.failure.map { " FAILED \($0)" } ?? ""
        return "\(entry.method) \(status) \(kind) \(entry.url)\(failure)"
    }
}
