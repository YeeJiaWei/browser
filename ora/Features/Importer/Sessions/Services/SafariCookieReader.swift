import Foundation

enum SafariCookieReader {
    private static var dataDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Containers/com.apple.Safari/Data/Library")
    }

    // Lists the default profile and one entry per profile data store found on disk.
    static func profiles() throws -> [BrowserProfile] {
        var profiles = [BrowserProfile(
            id: "default",
            displayName: "Default",
            source: .safari,
            cookieFileURL: dataDirectory.appendingPathComponent("Cookies/Cookies.binarycookies")
        )]

        let storesFolder = dataDirectory.appendingPathComponent("WebKit/WebsiteDataStore")
        let stores: [URL]
        do {
            stores = try FileManager.default.contentsOfDirectory(at: storesFolder, includingPropertiesForKeys: nil)
        } catch {
            if case .permissionDenied = ImportError.fromFileError(error) { throw ImportError.permissionDenied }
            return profiles
        }

        let cookieFiles = stores
            .map { $0.appendingPathComponent("Cookies/Cookies.binarycookies") }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { $0.path < $1.path }
        for (index, file) in cookieFiles.enumerated() {
            profiles.append(BrowserProfile(
                id: file.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent,
                displayName: "Profile \(index + 1)",
                source: .safari,
                cookieFileURL: file
            ))
        }
        return profiles
    }

    // Reads and parses the cookie file of one Safari profile.
    static func cookies(in profile: BrowserProfile) throws -> [ImportedCookie] {
        let data: Data
        do {
            data = try Data(contentsOf: profile.cookieFileURL)
        } catch {
            throw ImportError.fromFileError(error)
        }
        return try BinaryCookiesParser.parse(data)
    }
}
