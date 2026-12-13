import Foundation

enum ClaudeLocator {
    static let overrideKey = "mcp.claudePath"

    // Returns the first existing claude binary: the user's setting, then the usual install folders.
    static func locate(override: String?, home: String, isExecutable: (String) -> Bool) -> String? {
        var paths: [String] = []
        if let override, !override.isEmpty { paths.append(override) }
        paths += ["\(home)/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
        return paths.first(where: isExecutable)
    }
}
