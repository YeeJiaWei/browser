import Foundation

enum HTTPRequestParser {
    static let maxHeaderBytes = 64 * 1024
    static let maxBodyBytes = 64 * 1024 * 1024

    private static let headerEnd = Data("\r\n\r\n".utf8)

    // Parses one HTTP/1.1 request from the start of the buffer.
    static func parse(_ buffer: Data, maxBodyBytes: Int = maxBodyBytes) -> HTTPParseResult {
        guard let endRange = buffer.range(of: headerEnd) else {
            if buffer.count > maxHeaderBytes {
                return .failure(status: 431, reason: "Request headers are too large.")
            }
            return .incomplete
        }
        let headerData = buffer.subdata(in: buffer.startIndex ..< endRange.lowerBound)
        guard headerData.count <= maxHeaderBytes else {
            return .failure(status: 431, reason: "Request headers are too large.")
        }
        guard let headerText = String(data: headerData, encoding: .utf8) else {
            return .failure(status: 400, reason: "Request headers are not UTF-8.")
        }
        var lines = headerText.components(separatedBy: "\r\n")
        let requestLine = lines.removeFirst().split(separator: " ", omittingEmptySubsequences: true)
        guard requestLine.count == 3, requestLine[2].hasPrefix("HTTP/1.") else {
            return .failure(status: 400, reason: "Malformed request line.")
        }
        var headers: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else {
                return .failure(status: 400, reason: "Malformed header line.")
            }
            let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else {
                return .failure(status: 400, reason: "Malformed header line.")
            }
            headers[name] = headers[name].map { "\($0), \(value)" } ?? value
        }
        if headers["transfer-encoding"] != nil {
            return .failure(status: 411, reason: "Send the body with Content-Length.")
        }
        var bodyLength = 0
        if let lengthText = headers["content-length"] {
            guard let length = Int(lengthText), length >= 0 else {
                return .failure(status: 400, reason: "Invalid Content-Length.")
            }
            bodyLength = length
        }
        guard bodyLength <= maxBodyBytes else {
            return .failure(status: 413, reason: "Request body is larger than 64 MB.")
        }
        let bodyStart = endRange.upperBound
        guard buffer.endIndex - bodyStart >= bodyLength else {
            return .incomplete
        }
        let body = buffer.subdata(in: bodyStart ..< bodyStart + bodyLength)
        let request = HTTPRequest(
            method: String(requestLine[0]).uppercased(),
            target: String(requestLine[1]),
            headers: headers,
            body: body
        )
        return .request(request, consumed: bodyStart + bodyLength - buffer.startIndex)
    }
}
