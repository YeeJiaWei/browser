import Foundation

enum NextTabChoice {
    struct Candidate: Equatable {
        let id: UUID
        let isLoaded: Bool
        let lastAccessedAt: Date?
    }

    // Picks the tab to show after one closes: the most recently used loaded tab, else the most recently used tab.
    static func pick(from candidates: [Candidate], closing: Set<UUID>) -> UUID? {
        let open = candidates.filter { !closing.contains($0.id) }
        let byRecency = open.sorted {
            ($0.lastAccessedAt ?? .distantPast) > ($1.lastAccessedAt ?? .distantPast)
        }
        return (byRecency.first { $0.isLoaded } ?? byRecency.first)?.id
    }
}
