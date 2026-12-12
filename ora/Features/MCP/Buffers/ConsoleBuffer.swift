import Foundation

struct ConsoleBuffer {
    static let limit = 500
    static let levels: Set<String> = [
        "log", "info", "warning", "error", "debug", "trace", "dir", "table", "assert", "exception"
    ]

    private(set) var entries: [ConsoleEntry] = []

    // Records a console message from the page hook; ignores other messages and unknown levels.
    mutating func apply(_ message: [String: Any]) {
        guard message["type"] as? String == "console",
              let level = message["level"] as? String, Self.levels.contains(level)
        else {
            return
        }
        append(ConsoleEntry(level: level, text: BufferLimits.clip(message["text"] as? String ?? "")))
    }

    var byteCount: Int {
        entries.reduce(0) { $0 + Self.cost($1) }
    }

    // Appends an entry and drops the oldest ones past the entry limit or the byte budget.
    mutating func append(_ entry: ConsoleEntry) {
        entries.append(entry)
        entries.removeFirst(BufferLimits.dropCount(costs: entries.map(Self.cost), maxEntries: Self.limit))
    }

    private static func cost(_ entry: ConsoleEntry) -> Int {
        BufferLimits.cost([entry.level, entry.text])
    }
}
