import Foundation
@testable import Ora
import Testing

struct ChromeCookieDecryptorTests {
    private let password = Data("peanuts".utf8)
    private let plainWithoutPrefix = "5af4a569039b6898abbf465b8c4a1bd7"
    private let plainWithPrefix =
        "ac018d11242c39b1ec56a7eeb8448b612ff05e61738603b5aeb99e38b16df107854e93b6b70fa6bb9387f4d9fee1ac8b"

    private func encrypted(_ hex: String) -> Data {
        Data("v10".utf8) + Data(hex: hex)
    }

    @Test func derivesTheKnownKeyFromThePassword() throws {
        let key = try #require(ChromeCookieDecryptor.deriveKey(password: password))
        #expect(key == Data(hex: "d9a09d499b4e1b7461f28e67972c6dbd"))
    }

    @Test func decryptsAV10ValueWithoutTheHostHash() throws {
        let key = try #require(ChromeCookieDecryptor.deriveKey(password: password))
        let plain = ChromeCookieDecryptor.decrypt(encrypted(plainWithoutPrefix), key: key, hasHostHash: false)
        #expect(plain == Data("session-abc123".utf8))
    }

    @Test func dropsThe32ByteHostHashWhenTheDatabaseVersionHasOne() throws {
        let key = try #require(ChromeCookieDecryptor.deriveKey(password: password))
        let plain = ChromeCookieDecryptor.decrypt(encrypted(plainWithPrefix), key: key, hasHostHash: true)
        #expect(plain == Data("session-abc123".utf8))
    }

    @Test func rejectsAValueWithoutTheV10Prefix() throws {
        let key = try #require(ChromeCookieDecryptor.deriveKey(password: password))
        #expect(ChromeCookieDecryptor.decrypt(Data(hex: plainWithoutPrefix), key: key, hasHostHash: false) == nil)
    }

    @Test func rejectsAValueDecryptedWithTheWrongKey() {
        let wrongKey = Data(repeating: 1, count: 16)
        let plain = ChromeCookieDecryptor.decrypt(encrypted(plainWithoutPrefix), key: wrongKey, hasHostHash: false)
        #expect(plain != Data("session-abc123".utf8))
    }

    @Test func convertsChromeMicrosecondsToADate() throws {
        let date = try #require(ChromeCookieDecryptor.date(fromChromeMicroseconds: 13_300_000_000_000_000))
        #expect(date == Date(timeIntervalSince1970: 1_655_526_400))
    }

    @Test func treatsZeroMicrosecondsAsASessionCookie() {
        #expect(ChromeCookieDecryptor.date(fromChromeMicroseconds: 0) == nil)
    }
}

extension Data {
    init(hex: String) {
        var bytes: [UInt8] = []
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            bytes.append(UInt8(hex[index ..< next], radix: 16) ?? 0)
            index = next
        }
        self.init(bytes)
    }
}
