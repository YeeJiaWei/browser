import Foundation

struct NetworkBuffer {
    private(set) var entries: [NetworkEntry] = []

    var byteCount: Int {
        entries.reduce(0) { $0 + Self.cost($1) }
    }

    // Records a request, response, failure or finished resource message from the page hook.
    mutating func apply(_ message: [String: Any]) {
        let id = BufferLimits.clip(message["id"] as? String ?? "", to: BufferLimits.maxShortFieldCharacters)
        switch message["type"] as? String {
        case "request":
            append(NetworkEntry(
                requestID: id,
                method: short(message["method"], default: "GET"),
                url: BufferLimits.clip(message["url"] as? String ?? ""),
                kind: short(message["kind"], default: "")
            ))
        case "resource":
            let status = (message["status"] as? NSNumber)?.intValue ?? 0
            append(NetworkEntry(
                method: short(message["method"], default: "GET"),
                url: BufferLimits.clip(message["url"] as? String ?? ""),
                status: status > 0 ? status : nil,
                kind: short(message["kind"], default: ""),
                finished: true
            ))
        case "response":
            update(id) { entry in
                entry.status = (message["status"] as? NSNumber)?.intValue
                entry.finished = true
            }
        case "failed":
            update(id) { entry in
                let text = BufferLimits.clip(message["error"] as? String ?? "")
                entry.failure = text.isEmpty ? "failed" : text
                entry.finished = true
            }
        default:
            break
        }
    }

    // Appends an entry and drops the oldest ones past the entry limit or the byte budget.
    mutating func append(_ entry: NetworkEntry) {
        entries.append(entry)
        trim()
    }

    // Drops the oldest entries while the buffer holds too many entries or bytes.
    private mutating func trim() {
        entries.removeFirst(BufferLimits.dropCount(costs: entries.map(Self.cost), maxEntries: ConsoleBuffer.limit))
    }

    private static func cost(_ entry: NetworkEntry) -> Int {
        BufferLimits.cost([entry.requestID, entry.method, entry.url, entry.kind, entry.failure ?? ""])
    }

    // Returns a short page-supplied field cut to its limit, or the default when it is missing.
    private func short(_ value: Any?, default fallback: String) -> String {
        BufferLimits.clip(value as? String ?? fallback, to: BufferLimits.maxShortFieldCharacters)
    }

    // Changes the newest entry with a request id.
    private mutating func update(_ id: String, _ change: (inout NetworkEntry) -> Void) {
        guard !id.isEmpty, let index = entries.lastIndex(where: { $0.requestID == id }) else { return }
        change(&entries[index])
        trim()
    }
}
