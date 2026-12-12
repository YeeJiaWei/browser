import Foundation
import Security

enum ServerInfoFile {
    static var directory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ora-mcp", isDirectory: true)
    }

    static var fileURL: URL {
        directory.appendingPathComponent("server.json")
    }

    // Reads server.json, or returns nil when it is missing or unreadable.
    static func read() -> ServerInfo? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(ServerInfo.self, from: data)
    }

    // Writes server.json (0600) through a temp file and a rename.
    static func write(_ info: ServerInfo) throws {
        try ensureDirectory()
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(info)
        let tempURL = directory.appendingPathComponent(".server.json.\(ProcessInfo.processInfo.processIdentifier).tmp")
        guard FileManager.default.createFile(
            atPath: tempURL.path,
            contents: data,
            attributes: [.posixPermissions: 0o600]
        ) else {
            throw CocoaError(.fileWriteUnknown)
        }
        guard rename(tempURL.path, fileURL.path) == 0 else {
            try? FileManager.default.removeItem(at: tempURL)
            throw CocoaError(.fileWriteUnknown)
        }
    }

    // Returns the token kept in server.json, or makes a new one.
    static func loadOrCreateToken() -> String {
        if let token = read()?.token, isValidToken(token) {
            return token
        }
        return makeToken()
    }

    // Tells whether a token is 64 lowercase hex characters.
    static func isValidToken(_ token: String) -> Bool {
        token.count == 64 && token.allSatisfy { $0.isHexDigit && !$0.isUppercase }
    }

    // Makes a token from 32 random bytes, as hex.
    static func makeToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        if SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes) != errSecSuccess {
            bytes = (0 ..< 32).map { _ in UInt8.random(in: 0 ... 255) }
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    // Creates ~/.ora-mcp with mode 0700, or resets the mode when it exists.
    private static func ensureDirectory() throws {
        let manager = FileManager.default
        if !manager.fileExists(atPath: directory.path) {
            try manager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)
    }
}
