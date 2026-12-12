import CommonCrypto
import Foundation

enum ChromeCookieDecryptor {
    static let versionPrefix = Data("v10".utf8)
    static let hostHashLength = 32
    static let metaVersionWithHostHash = 24
    private static let salt = Data("saltysalt".utf8)
    private static let rounds: UInt32 = 1003
    private static let keyLength = kCCKeySizeAES128

    // Derives the AES key from the Keychain password with PBKDF2-HMAC-SHA1.
    static func deriveKey(password: Data) -> Data? {
        var key = Data(count: keyLength)
        let status = key.withUnsafeMutableBytes { keyBytes in
            password.withUnsafeBytes { passwordBytes in
                salt.withUnsafeBytes { saltBytes in
                    CCKeyDerivationPBKDF(
                        CCPBKDFAlgorithm(kCCPBKDF2),
                        passwordBytes.bindMemory(to: Int8.self).baseAddress,
                        password.count,
                        saltBytes.bindMemory(to: UInt8.self).baseAddress,
                        salt.count,
                        CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA1),
                        rounds,
                        keyBytes.bindMemory(to: UInt8.self).baseAddress,
                        keyLength
                    )
                }
            }
        }
        return status == kCCSuccess ? key : nil
    }

    // Decrypts a v10 cookie value; returns nil when the value has another format or the key is wrong.
    static func decrypt(_ encrypted: Data, key: Data, hasHostHash: Bool) -> Data? {
        guard encrypted.starts(with: versionPrefix) else { return nil }
        let cipherText = Data(encrypted.dropFirst(versionPrefix.count))
        guard !cipherText.isEmpty, cipherText.count % kCCBlockSizeAES128 == 0 else { return nil }
        let iv = Data(repeating: 0x20, count: kCCBlockSizeAES128)

        var plain = Data(count: cipherText.count + kCCBlockSizeAES128)
        var plainLength = 0
        let capacity = plain.count
        let status = plain.withUnsafeMutableBytes { plainBytes in
            cipherText.withUnsafeBytes { cipherBytes in
                key.withUnsafeBytes { keyBytes in
                    iv.withUnsafeBytes { ivBytes in
                        CCCrypt(
                            CCOperation(kCCDecrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyBytes.baseAddress,
                            key.count,
                            ivBytes.baseAddress,
                            cipherBytes.baseAddress,
                            cipherText.count,
                            plainBytes.baseAddress,
                            capacity,
                            &plainLength
                        )
                    }
                }
            }
        }
        guard status == kCCSuccess else { return nil }
        let decrypted = plain.prefix(plainLength)
        if hasHostHash {
            guard decrypted.count >= hostHashLength else { return nil }
            return Data(decrypted.dropFirst(hostHashLength))
        }
        return Data(decrypted)
    }

    // Converts Chrome's microseconds since 1601-01-01 to a date; zero means a session cookie.
    static func date(fromChromeMicroseconds microseconds: Int64) -> Date? {
        guard microseconds > 0 else { return nil }
        let secondsFrom1601To1970: Double = 11_644_473_600
        return Date(timeIntervalSince1970: Double(microseconds) / 1_000_000 - secondsFrom1601To1970)
    }
}
