import Foundation

struct NetworkBuffer {
    private(set) var entries: [NetworkEntry] = []

    // Records a request, response, failure or finished resource message from the page hook.
    mutating func apply(_ message: [String: Any]) {
        let id = message["id"] as? String ?? ""
        switch message["type"] as? String {
        case "request":
            append(NetworkEntry(
                requestID: id,
                method: message["method"] as? String ?? "GET",
                url: message["url"] as? String ?? "",
                kind: message["kind"] as? String ?? ""
            ))
        case "resource":
            let status = (message["status"] as? NSNumber)?.intValue ?? 0
            append(NetworkEntry(
                method: message["method"] as? String ?? "GET",
                url: message["url"] as? String ?? "",
                status: status > 0 ? status : nil,
                kind: message["kind"] as? String ?? "",
                finished: true
            ))
        case "response":
            update(id) { entry in
                entry.status = (message["status"] as? NSNumber)?.intValue
                entry.finished = true
            }
        case "failed":
            update(id) { entry in
                let text = message["error"] as? String ?? ""
                entry.failure = text.isEmpty ? "failed" : text
                entry.finished = true
            }
        default:
            break
        }
    }

    // Appends an entry and drops the oldest one past the limit.
    mutating func append(_ entry: NetworkEntry) {
        if entries.count >= ConsoleBuffer.limit {
            entries.removeFirst(entries.count - ConsoleBuffer.limit + 1)
        }
        entries.append(entry)
    }

    // Changes the newest entry with a request id.
    private mutating func update(_ id: String, _ change: (inout NetworkEntry) -> Void) {
        guard !id.isEmpty, let index = entries.lastIndex(where: { $0.requestID == id }) else { return }
        change(&entries[index])
    }
}
