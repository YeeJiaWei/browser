import Foundation

struct BrowserProfile: Identifiable, Hashable {
    let id: String
    let displayName: String
    let source: ImportSource
    let cookieFileURL: URL
}
