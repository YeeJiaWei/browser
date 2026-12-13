import Foundation

enum FindValidator {
    // Keeps the candidates the model named: known refs only, no duplicates, at most 5, in the model's order.
    static func validate(_ matches: [FindMatch], candidates: [FindCandidate]) -> [FindCandidate] {
        let byRef = Dictionary(candidates.map { ($0.ref, $0) }, uniquingKeysWith: { first, _ in first })
        var seen = Set<String>()
        var kept: [FindCandidate] = []
        for match in matches {
            guard let candidate = byRef[match.ref], seen.insert(match.ref).inserted else { continue }
            kept.append(candidate)
            if kept.count == FindPrompt.maxMatches { break }
        }
        return kept
    }
}
