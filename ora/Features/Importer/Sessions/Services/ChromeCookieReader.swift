import Foundation
import OSLog
import SQLite3

private let logger = Logger(subsystem: "com.orabrowser.ora", category: "ChromeCookieReader")

struct ChromeCookieReader {
    var browser: ChromiumBrowser = .chrome
    var readPassword: (ChromiumBrowser) throws -> Data = {
        try KeychainPasswordReader.password(service: $0.keychainService, account: $0.keychainAccount)
    }

    // Reads and decrypts every cookie of one profile from a temporary copy of its database.
    func cookies(in profile: BrowserProfile) throws -> [ImportedCookie] {
        let workFolder = try makeWorkFolder()
        defer { try? FileManager.default.removeItem(at: workFolder) }

        let copy = try copyDatabase(of: profile, into: workFolder)
        return try readCookies(from: copy)
    }

    private func makeWorkFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700]
        )
        return folder
    }

    private func copyDatabase(of profile: BrowserProfile, into folder: URL) throws -> URL {
        let source = profile.cookieFileURL
        let target = folder.appendingPathComponent("Cookies")
        do {
            try FileManager.default.copyItem(at: source, to: target)
        } catch {
            throw ImportError.fromFileError(error)
        }
        for suffix in ["-wal", "-shm"] {
            let sidecar = URL(fileURLWithPath: source.path + suffix)
            try? FileManager.default.copyItem(at: sidecar, to: URL(fileURLWithPath: target.path + suffix))
        }
        return target
    }

    private func readCookies(from database: URL) throws -> [ImportedCookie] {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(database.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let handle else {
            sqlite3_close(handle)
            throw ImportError.databaseUnreadable
        }
        defer { sqlite3_close(handle) }

        let hasHostHash = (metaVersion(in: handle) ?? 0) >= ChromeCookieDecryptor.metaVersionWithHostHash
        let sql = """
        SELECT host_key, name, value, encrypted_value, path, expires_utc, is_secure, is_httponly, samesite, has_expires
        FROM cookies
        """
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK else {
            throw ImportError.databaseUnreadable
        }
        defer { sqlite3_finalize(statement) }

        var key: Data?
        var cookies: [ImportedCookie] = []
        var skipped = 0
        while sqlite3_step(statement) == SQLITE_ROW {
            let encrypted = blob(statement, column: 3)
            var valueData = Data(text(statement, column: 2).utf8)
            if !encrypted.isEmpty {
                if key == nil { key = try loadKey() }
                guard let key, let plain = ChromeCookieDecryptor.decrypt(encrypted, key: key, hasHostHash: hasHostHash)
                else {
                    skipped += 1
                    continue
                }
                valueData = plain
            }
            guard let value = String(data: valueData, encoding: .utf8) else {
                skipped += 1
                continue
            }
            cookies.append(ImportedCookie(
                domain: text(statement, column: 0),
                name: text(statement, column: 1),
                value: value,
                path: text(statement, column: 4),
                isSecure: sqlite3_column_int(statement, 6) != 0,
                isHttpOnly: sqlite3_column_int(statement, 7) != 0,
                sameSite: sameSite(Int(sqlite3_column_int(statement, 8))),
                expiresAt: sqlite3_column_int(statement, 9) != 0
                    ? ChromeCookieDecryptor.date(fromChromeMicroseconds: sqlite3_column_int64(statement, 5))
                    : nil
            ))
        }
        if skipped > 0 { logger.info("Skipped \(skipped) cookies that could not be decrypted") }
        return cookies
    }

    private func loadKey() throws -> Data {
        let password = try readPassword(browser)
        guard let key = ChromeCookieDecryptor.deriveKey(password: password) else {
            throw ImportError.decryptionFailed
        }
        return key
    }

    private func metaVersion(in handle: OpaquePointer) -> Int? {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, "SELECT value FROM meta WHERE key = 'version'", -1, &statement, nil)
            == SQLITE_OK
        else { return nil }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return Int(text(statement, column: 0))
    }

    private func sameSite(_ rawValue: Int) -> ImportedCookie.SameSite? {
        switch rawValue {
        case 0: .unrestricted
        case 1: .lax
        case 2: .strict
        default: nil
        }
    }

    private func text(_ statement: OpaquePointer?, column: Int32) -> String {
        guard let cString = sqlite3_column_text(statement, column) else { return "" }
        return String(cString: cString)
    }

    private func blob(_ statement: OpaquePointer?, column: Int32) -> Data {
        guard let bytes = sqlite3_column_blob(statement, column) else { return Data() }
        return Data(bytes: bytes, count: Int(sqlite3_column_bytes(statement, column)))
    }
}
