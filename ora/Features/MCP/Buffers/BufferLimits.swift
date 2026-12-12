import Foundation

enum BufferLimits {
    static let maxFieldCharacters = 10000
    static let maxShortFieldCharacters = 100
    static let maxBytes = 4 * 1024 * 1024
    static let entryOverheadBytes = 64

    // Cuts a page-supplied text to the longest length a buffer stores.
    static func clip(_ text: String, to limit: Int = maxFieldCharacters) -> String {
        text.count > limit ? String(text.prefix(limit)) : text
    }

    // Returns the bytes an entry takes in a buffer, counting its text fields.
    static func cost(_ fields: [String]) -> Int {
        fields.reduce(entryOverheadBytes) { $0 + $1.utf8.count }
    }

    // Returns how many of the oldest entries to drop so at most maxEntries and maxBytes remain (the newest stays).
    static func dropCount(costs: [Int], maxEntries: Int) -> Int {
        var drop = max(costs.count - maxEntries, 0)
        var remaining = costs.dropFirst(drop).reduce(0, +)
        while remaining > maxBytes, drop < costs.count - 1 {
            remaining -= costs[drop]
            drop += 1
        }
        return drop
    }
}
