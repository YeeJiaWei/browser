import Foundation

enum ChromeProfileReader {
    // Lists every profile named in the browser's Local State file.
    static func profiles(for browser: ChromiumBrowser = .chrome) throws -> [BrowserProfile] {
        let localState = browser.supportDirectory.appendingPathComponent("Local State")
        let data: Data
        do {
            data = try Data(contentsOf: localState)
        } catch {
            throw ImportError.fromFileError(error)
        }
        return try profiles(fromLocalState: data, browser: browser)
    }

    static func profiles(fromLocalState data: Data, browser: ChromiumBrowser) throws -> [BrowserProfile] {
        guard
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let profile = root["profile"] as? [String: Any],
            let infoCache = profile["info_cache"] as? [String: [String: Any]]
        else { throw ImportError.invalidCookieFile }

        return infoCache.map { folder, info in
            let name = info["name"] as? String ?? folder
            let userName = info["user_name"] as? String ?? ""
            return BrowserProfile(
                id: folder,
                displayName: userName.isEmpty ? name : "\(name) (\(userName))",
                source: .chrome,
                cookieFileURL: cookieFileURL(profileFolder: browser.supportDirectory.appendingPathComponent(folder))
            )
        }
        .sorted { $0.id.localizedStandardCompare($1.id) == .orderedAscending }
    }

    private static func cookieFileURL(profileFolder: URL) -> URL {
        let network = profileFolder.appendingPathComponent("Network/Cookies")
        if FileManager.default.fileExists(atPath: network.path) { return network }
        return profileFolder.appendingPathComponent("Cookies")
    }
}
