import Foundation

struct FindCandidate: Codable, Equatable {
    static let maxLineLength = 400

    let ref: String
    let role: String
    var name: String = ""
    var label: String?
    var placeholder: String?
    var title: String?
    var href: String?
    var type: String?
    var value: String?
    let x: Int
    let y: Int

    // Decodes the candidate list a page script returned as JSON text.
    static func decodeList(_ json: String) throws -> [FindCandidate] {
        try JSONDecoder().decode([FindCandidate].self, from: Data(json.utf8))
    }

    // Returns the line the model reads: ref, role, name, extras and the centre point.
    var promptLine: String {
        var parts = ["\(ref) \(role)"]
        if !name.isEmpty { parts.append("\"\(Self.clean(name))\"") }
        if let label, !label.isEmpty { parts.append("label=\"\(Self.clean(label))\"") }
        if let placeholder, !placeholder.isEmpty { parts.append("placeholder=\"\(Self.clean(placeholder))\"") }
        if let title, !title.isEmpty { parts.append("title=\"\(Self.clean(title))\"") }
        if let href, !href.isEmpty { parts.append("href=\"\(Self.clean(String(href.prefix(80))))\"") }
        if let type, !type.isEmpty { parts.append("type=\(Self.clean(type))") }
        if type?.lowercased() != "password", let value, !value.isEmpty {
            parts.append("value=\"\(Self.clean(String(value.prefix(40))))\"")
        }
        parts.append("at (\(x), \(y))")
        return String(parts.joined(separator: " ").prefix(Self.maxLineLength))
    }

    // Returns the line `find` prints for a match: role "name" [ref] at (x, y).
    var resultLine: String {
        let quoted = name.isEmpty ? "" : " \"\(name.replacingOccurrences(of: "\"", with: "'"))\""
        return "\(role)\(quoted) [\(ref)] at (\(x), \(y))"
    }

    // Puts a value on one line and swaps double quotes for single quotes.
    private static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "\"", with: "'")
            .components(separatedBy: .newlines).joined(separator: " ")
    }
}
