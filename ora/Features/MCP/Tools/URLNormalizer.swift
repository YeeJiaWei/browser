import Foundation

enum URLNormalizer {
    static let allowedSchemes = ["http", "https"]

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

    // Returns the normalized URL when its scheme is http or https (or it is about:blank); throws otherwise.
    static func allowedURL(_ text: String) throws -> URL {
        let urlText = normalize(text)
        guard let url = URL(string: urlText) else { throw AgentError("\(urlText) is not a valid URL.") }
        let scheme = url.scheme?.lowercased() ?? ""
        let isBlank = urlText.lowercased() == "about:blank"
        guard allowedSchemes.contains(scheme) || isBlank else {
            throw AgentError("The \"\(scheme)\" scheme is not allowed. Use http, https or about:blank.")
        }
        return url
    }
}
