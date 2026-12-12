import Foundation

struct ChromiumBrowser {
    let name: String
    let supportDirectoryName: String
    let keychainService: String
    let keychainAccount: String

    static let chrome = ChromiumBrowser(
        name: "Chrome",
        supportDirectoryName: "Google/Chrome",
        keychainService: "Chrome Safe Storage",
        keychainAccount: "Chrome"
    )

    var supportDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support")
            .appendingPathComponent(supportDirectoryName)
    }
}
