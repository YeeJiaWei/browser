import Foundation
@testable import Ora
import Testing

struct BinaryCookiesParserTests {
    private struct Fixture {
        var domain = ".example.com"
        var name = "sid"
        var value = "made-up-value"
        var path = "/"
        var flags: UInt32 = 0
        var expiry: Double = 0
    }

    private func littleEndian(_ value: UInt32) -> [UInt8] {
        (0 ..< 4).map { UInt8((value >> (8 * UInt32($0))) & 0xFF) }
    }

    private func bigEndian(_ value: UInt32) -> [UInt8] {
        littleEndian(value).reversed()
    }

    private func record(_ fixture: Fixture) -> [UInt8] {
        let strings = [fixture.domain, fixture.name, fixture.path, fixture.value].map { Array($0.utf8) + [0] }
        let headerSize: UInt32 = 56
        var offsets: [UInt32] = []
        var next = headerSize
        for string in strings {
            offsets.append(next)
            next += UInt32(string.count)
        }
        var bytes: [UInt8] = []
        bytes += littleEndian(next)
        bytes += littleEndian(0)
        bytes += littleEndian(fixture.flags)
        bytes += littleEndian(0)
        offsets.forEach { bytes += littleEndian($0) }
        bytes += [UInt8](repeating: 0, count: 8)
        bytes += withUnsafeBytes(of: fixture.expiry.bitPattern.littleEndian) { Array($0) }
        bytes += [UInt8](repeating: 0, count: 8)
        strings.forEach { bytes += $0 }
        return bytes
    }

    private func file(_ fixtures: [Fixture]) -> Data {
        let records = fixtures.map(record)
        var page: [UInt8] = [0, 0, 1, 0] + littleEndian(UInt32(records.count))
        var offset = UInt32(8 + records.count * 4 + 4)
        for record in records {
            page += littleEndian(offset)
            offset += UInt32(record.count)
        }
        page += littleEndian(0)
        records.forEach { page += $0 }

        var bytes = Array("cook".utf8) + bigEndian(1) + bigEndian(UInt32(page.count))
        bytes += page
        bytes += [UInt8](repeating: 0, count: 8)
        return Data(bytes)
    }

    @Test func parsesTheFieldsOfACookie() throws {
        let fixture = Fixture(flags: 0x5, expiry: 700_000_000)
        let cookies = try BinaryCookiesParser.parse(file([fixture]))
        let cookie = try #require(cookies.first)
        #expect(cookies.count == 1)
        #expect(cookie.domain == ".example.com")
        #expect(cookie.name == "sid")
        #expect(cookie.value == "made-up-value")
        #expect(cookie.path == "/")
        #expect(cookie.isSecure)
        #expect(cookie.isHttpOnly)
        #expect(cookie.expiresAt == Date(timeIntervalSince1970: 700_000_000 + 978_307_200))
    }

    @Test func readsSeveralCookiesAndTheirFlagsSeparately() throws {
        let plain = Fixture(name: "a", flags: 0)
        let secure = Fixture(name: "b", flags: 0x1)
        let cookies = try BinaryCookiesParser.parse(file([plain, secure]))
        #expect(cookies.map(\.name) == ["a", "b"])
        #expect(cookies.map(\.isSecure) == [false, true])
        #expect(cookies.map(\.isHttpOnly) == [false, false])
    }

    @Test func treatsAZeroExpiryAsASessionCookie() throws {
        let cookies = try BinaryCookiesParser.parse(file([Fixture(expiry: 0)]))
        #expect(cookies.first?.expiresAt == nil)
    }

    @Test func rejectsAFileWithoutTheMagicBytes() {
        #expect(throws: ImportError.invalidCookieFile) {
            try BinaryCookiesParser.parse(Data("nope-not-cookies".utf8))
        }
    }

    @Test func rejectsATruncatedFile() {
        let truncated = file([Fixture()]).prefix(20)
        #expect(throws: ImportError.invalidCookieFile) {
            try BinaryCookiesParser.parse(Data(truncated))
        }
    }
}
