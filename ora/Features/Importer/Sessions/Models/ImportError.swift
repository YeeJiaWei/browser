import Foundation

enum ImportError: LocalizedError, Equatable {
    case permissionDenied
    case keychainDenied
    case keychainItemMissing
    case cookieFileMissing
    case databaseUnreadable
    case decryptionFailed
    case invalidCookieFile

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            "Ora cannot read this browser's files. Allow Ora in Full Disk Access, then try again."
        case .keychainDenied:
            "Access to the browser's Keychain item was denied. Choose Allow in the Keychain prompt and try again."
        case .keychainItemMissing:
            "The browser's Keychain item was not found. Open the browser once and try again."
        case .cookieFileMissing:
            "This profile has no cookie file."
        case .databaseUnreadable:
            "The cookie database could not be read."
        case .decryptionFailed:
            "The cookies could not be decrypted."
        case .invalidCookieFile:
            "The cookie file has an unknown format."
        }
    }

    var needsFullDiskAccess: Bool { self == .permissionDenied }

    static func fromFileError(_ error: Error) -> ImportError {
        let nsError = error as NSError
        if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileReadNoPermissionError {
            return .permissionDenied
        }
        if nsError.domain == NSCocoaErrorDomain, nsError.code == NSFileReadNoSuchFileError {
            return .cookieFileMissing
        }
        if nsError.domain == NSPOSIXErrorDomain, nsError.code == Int(EPERM) || nsError.code == Int(EACCES) {
            return .permissionDenied
        }
        if let underlying = nsError.userInfo[NSUnderlyingErrorKey] as? Error, underlying as NSError !== nsError {
            return fromFileError(underlying)
        }
        return .cookieFileMissing
    }
}
