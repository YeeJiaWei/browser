import Foundation

enum NextTabChoice {
    // Picks the tab to show after one closes: the next tab in the list, else the previous one.
    static func pick(in ordered: [UUID], closing closedID: UUID, skipping: Set<UUID>) -> UUID? {
        let open = { (id: UUID) in id != closedID && !skipping.contains(id) }
        guard let index = ordered.firstIndex(of: closedID) else { return ordered.first(where: open) }
        return ordered[(index + 1)...].first(where: open) ?? ordered[..<index].last(where: open)
    }
}
