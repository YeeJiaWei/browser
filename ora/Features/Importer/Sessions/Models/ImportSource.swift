import Foundation

enum ImportSource: String, CaseIterable, Identifiable {
    case chrome = "Chrome"
    case safari = "Safari"

    var id: String { rawValue }
}
