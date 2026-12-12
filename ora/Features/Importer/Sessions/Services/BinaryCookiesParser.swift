import Foundation

enum BinaryCookiesParser {
    private static let secureFlag: UInt32 = 0x1
    private static let httpOnlyFlag: UInt32 = 0x4
    private static let secondsFrom1970To2001: TimeInterval = 978_307_200

    // Parses the contents of a Safari Cookies.binarycookies file.
    static func parse(_ data: Data) throws -> [ImportedCookie] {
        guard data.count >= 8, data.prefix(4) == Data("cook".utf8) else { throw ImportError.invalidCookieFile }
        let pageCount = Int(try data.uint32(at: 4, bigEndian: true))
        var pageSizes: [Int] = []
        for index in 0 ..< pageCount {
            pageSizes.append(Int(try data.uint32(at: 8 + index * 4, bigEndian: true)))
        }

        var cookies: [ImportedCookie] = []
        var pageStart = 8 + pageCount * 4
        for size in pageSizes {
            guard pageStart + size <= data.count else { throw ImportError.invalidCookieFile }
            cookies += try parsePage(data.subdata(in: pageStart ..< pageStart + size))
            pageStart += size
        }
        return cookies
    }

    private static func parsePage(_ page: Data) throws -> [ImportedCookie] {
        let cookieCount = Int(try page.uint32(at: 4, bigEndian: false))
        var cookies: [ImportedCookie] = []
        for index in 0 ..< cookieCount {
            let offset = Int(try page.uint32(at: 8 + index * 4, bigEndian: false))
            cookies.append(try parseCookie(page, at: offset))
        }
        return cookies
    }

    private static func parseCookie(_ page: Data, at start: Int) throws -> ImportedCookie {
        let flags = try page.uint32(at: start + 8, bigEndian: false)
        let domainOffset = Int(try page.uint32(at: start + 16, bigEndian: false))
        let nameOffset = Int(try page.uint32(at: start + 20, bigEndian: false))
        let pathOffset = Int(try page.uint32(at: start + 24, bigEndian: false))
        let valueOffset = Int(try page.uint32(at: start + 28, bigEndian: false))
        let expiry = try page.double(at: start + 40)

        return ImportedCookie(
            domain: try page.cString(at: start + domainOffset),
            name: try page.cString(at: start + nameOffset),
            value: try page.cString(at: start + valueOffset),
            path: try page.cString(at: start + pathOffset),
            isSecure: flags & secureFlag != 0,
            isHttpOnly: flags & httpOnlyFlag != 0,
            sameSite: nil,
            expiresAt: expiry > 0 ? Date(timeIntervalSince1970: expiry + secondsFrom1970To2001) : nil
        )
    }
}

private extension Data {
    func uint32(at offset: Int, bigEndian: Bool) throws -> UInt32 {
        guard offset >= 0, offset + 4 <= count else { throw ImportError.invalidCookieFile }
        let bytes = (0 ..< 4).map { UInt32(self[startIndex + offset + $0]) }
        if bigEndian {
            return bytes[0] << 24 | bytes[1] << 16 | bytes[2] << 8 | bytes[3]
        }
        return bytes[3] << 24 | bytes[2] << 16 | bytes[1] << 8 | bytes[0]
    }

    func double(at offset: Int) throws -> Double {
        guard offset >= 0, offset + 8 <= count else { throw ImportError.invalidCookieFile }
        var bits: UInt64 = 0
        for index in 0 ..< 8 {
            bits |= UInt64(self[startIndex + offset + index]) << (8 * UInt64(index))
        }
        return Double(bitPattern: bits)
    }

    func cString(at offset: Int) throws -> String {
        guard offset >= 0, offset < count else { throw ImportError.invalidCookieFile }
        let tail = self[(startIndex + offset)...]
        guard let end = tail.firstIndex(of: 0) else { throw ImportError.invalidCookieFile }
        return String(decoding: self[(startIndex + offset) ..< end], as: UTF8.self)
    }
}
