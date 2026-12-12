import Foundation
import Security

enum KeychainPasswordReader {
    // Reads a generic password from the Keychain; macOS asks the user to allow the access.
    static func password(service: String, account: String) throws -> Data {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess:
            guard let data = result as? Data else { throw ImportError.keychainItemMissing }
            return data
        case errSecItemNotFound:
            throw ImportError.keychainItemMissing
        default:
            throw ImportError.keychainDenied
        }
    }
}
