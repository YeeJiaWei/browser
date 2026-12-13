import Foundation

enum BatchEntry {
    case succeeded(tool: String, content: [ToolContent])
    case failed(tool: String, message: String)
}

struct BatchOutcome {
    static let keptImages = 3

    let content: [ToolContent]
    let isError: Bool

    // Builds the batch result from the finished entries and the number of actions that did not run.
    static func assemble(entries: [BatchEntry], notRunFrom: Int?, total: Int, stoppedByTimeLimit: Bool, stopOnError: Bool) -> BatchOutcome {
        var imagesLeft = entries.reduce(0) { $0 + imageCount($1) }
        var blocks: [ToolContent] = []
        for (offset, entry) in entries.enumerated() {
            let number = offset + 1
            switch entry {
            case let .failed(tool, message):
                blocks.append(.text("[\(number)] \(tool): ERROR \(message)"))
            case let .succeeded(tool, content):
                let text = content.compactMap { item -> String? in
                    if case let .text(value) = item { value } else { nil }
                }.joined(separator: "\n")
                blocks.append(.text("[\(number)] \(tool): \(text.isEmpty ? "(no text)" : text)"))
                for item in content {
                    guard case .image = item else { continue }
                    if imagesLeft > keptImages {
                        blocks.append(.text(
                            "[\(number)] \(tool): image omitted (only the last \(keptImages) images of a batch are returned)"
                        ))
                    } else {
                        blocks.append(item)
                    }
                    imagesLeft -= 1
                }
            }
        }
        if let line = notRunLine(from: notRunFrom, total: total, stoppedByTimeLimit: stoppedByTimeLimit) {
            blocks.append(.text(line))
        }
        let failures = entries.filter { if case .failed = $0 { true } else { false } }.count
        let isError = stopOnError ? failures > 0 : (failures == entries.count && !entries.isEmpty)
        return BatchOutcome(content: blocks, isError: isError)
    }

    // Returns the line that lists the actions that did not run, or nil when all ran.
    static func notRunLine(from first: Int?, total: Int, stoppedByTimeLimit: Bool) -> String? {
        guard let first, first <= total else { return nil }
        let range = first == total ? "[\(total)]" : "[\(first)]..[\(total)]"
        let prefix = stoppedByTimeLimit ? "The batch time limit passed. " : ""
        return "\(prefix)Not run: \(range)"
    }

    // Counts the images an entry returned.
    private static func imageCount(_ entry: BatchEntry) -> Int {
        guard case let .succeeded(_, content) = entry else { return 0 }
        return content.filter { if case .image = $0 { true } else { false } }.count
    }
}
