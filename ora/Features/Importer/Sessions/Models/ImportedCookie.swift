import Foundation

struct ImportedCookie: Equatable {
    enum SameSite {
        case unrestricted
        case lax
        case strict
    }

    let domain: String
    let name: String
    let value: String
    let path: String
    let isSecure: Bool
    let isHttpOnly: Bool
    let sameSite: SameSite?
    let expiresAt: Date?
}
