import Foundation

enum SessionLabel {
    nonisolated static let header = "Ora-Session-Label"
    nonisolated static let maxLength = 40

    // Strips control characters, trims and cuts a raw label to 40 characters; returns nil when nothing is left.
    nonisolated static func sanitize(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let cleaned = String(String.UnicodeScalarView(raw.unicodeScalars.filter { !CharacterSet.controlCharacters.contains($0) }))
        let cut = String(cleaned.trimmingCharacters(in: .whitespaces).prefix(maxLength))
        let trimmed = cut.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }

    // Returns the base name of a working directory, or nil for the root or an empty path.
    nonisolated static func folderName(ofPath path: String) -> String? {
        let name = (path as NSString).lastPathComponent
        return name == "/" ? nil : sanitize(name)
    }

    // Encodes a label so that any characters travel safely in an HTTP header.
    nonisolated static func encodeForHeader(_ label: String) -> String {
        label.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "-_. "))) ?? ""
    }

    // Reads a label from a header value that encodeForHeader produced.
    nonisolated static func decodeFromHeader(_ value: String?) -> String? {
        guard let value else { return nil }
        return sanitize(value.removingPercentEncoding ?? value)
    }

    // Returns the label, or the label with " 2", " 3", ... when a live session already uses it.
    nonisolated static func unique(_ label: String, among liveLabels: [String]) -> String {
        let taken = Set(liveLabels)
        if !taken.contains(label) { return label }
        var number = 2
        while taken.contains("\(label) \(number)") { number += 1 }
        return "\(label) \(number)"
    }
}
