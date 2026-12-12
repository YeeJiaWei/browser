import Foundation
import WebKit

enum CookieStoreWriter {
    // Builds an HTTPCookie, or nil when the cookie is already expired or invalid.
    static func httpCookie(from cookie: ImportedCookie, now: Date = Date()) -> HTTPCookie? {
        if let expiresAt = cookie.expiresAt, expiresAt <= now { return nil }

        var properties: [HTTPCookiePropertyKey: Any] = [
            .domain: cookie.domain,
            .path: cookie.path.isEmpty ? "/" : cookie.path,
            .name: cookie.name,
            .value: cookie.value
        ]
        if cookie.isSecure { properties[.secure] = "TRUE" }
        if cookie.isHttpOnly { properties[HTTPCookiePropertyKey("HttpOnly")] = "TRUE" }
        if let expiresAt = cookie.expiresAt { properties[.expires] = expiresAt }
        switch cookie.sameSite {
        case .lax: properties[.sameSitePolicy] = HTTPCookieStringPolicy.sameSiteLax
        case .strict: properties[.sameSitePolicy] = HTTPCookieStringPolicy.sameSiteStrict
        case .unrestricted, nil: break
        }
        return HTTPCookie(properties: properties)
    }

    // Writes the cookies into a Space's cookie store and returns how many were written.
    @MainActor
    static func write(_ cookies: [ImportedCookie], into store: WKHTTPCookieStore, now: Date = Date()) async -> Int {
        var written = 0
        for cookie in cookies {
            guard let httpCookie = httpCookie(from: cookie, now: now) else { continue }
            await store.setCookie(httpCookie)
            written += 1
        }
        return written
    }
}
