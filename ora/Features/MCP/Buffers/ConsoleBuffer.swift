import Foundation

struct ConsoleBuffer {
    static let limit = 500

    private(set) var entries: [ConsoleEntry] = []

    // Records a console message from the page hook; ignores other messages.
    mutating func apply(_ message: [String: Any]) {
        guard message["type"] as? String == "console" else { return }
        append(ConsoleEntry(level: message["level"] as? String ?? "log", text: message["text"] as? String ?? ""))
    }

    // Appends an entry and drops the oldest one past the limit.
    mutating func append(_ entry: ConsoleEntry) {
        if entries.count >= Self.limit {
            entries.removeFirst(entries.count - Self.limit + 1)
        }
        entries.append(entry)
    }
}
