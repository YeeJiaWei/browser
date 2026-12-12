import Foundation

enum URLNormalizer {
    // Returns the URL text with https:// added when it has no scheme, or about:blank when empty.
    static func normalize(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "about:blank" }
        guard let colon = trimmed.firstIndex(of: ":") else { return "https://\(trimmed)" }
        let scheme = trimmed[..<colon]
        let rest = trimmed[trimmed.index(after: colon)...]
        let schemeIsValid = !scheme.isEmpty
            && !scheme.contains(".")
            && scheme.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "+" || $0 == "-") }
        let restStartsWithDigit = rest.first.map { $0.isASCII && $0.isNumber } ?? false
        return schemeIsValid && !restStartsWithDigit ? trimmed : "https://\(trimmed)"
    }
}
