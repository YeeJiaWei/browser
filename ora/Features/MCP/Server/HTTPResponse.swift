import Foundation

struct HTTPResponse: Equatable {
    var status: Int
    var headers: [String: String] = [:]
    var body = Data()

    private static let reasons: [Int: String] = [
        200: "OK", 202: "Accepted", 400: "Bad Request", 401: "Unauthorized", 403: "Forbidden",
        404: "Not Found", 405: "Method Not Allowed", 411: "Length Required", 413: "Content Too Large",
        431: "Request Header Fields Too Large", 500: "Internal Server Error"
    ]

    // Builds a response with a JSON body.
    static func json(_ object: Any, status: Int = 200, headers: [String: String] = [:]) -> HTTPResponse {
        let body = (try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])) ?? Data()
        var allHeaders = headers
        allHeaders["Content-Type"] = "application/json"
        return HTTPResponse(status: status, headers: allHeaders, body: body)
    }

    // Builds a response with a plain text body.
    static func text(_ message: String, status: Int, headers: [String: String] = [:]) -> HTTPResponse {
        var allHeaders = headers
        allHeaders["Content-Type"] = "text/plain; charset=utf-8"
        return HTTPResponse(status: status, headers: allHeaders, body: Data(message.utf8))
    }

    // Returns the response as bytes to write on the connection.
    func serialized(keepAlive: Bool) -> Data {
        var head = "HTTP/1.1 \(status) \(Self.reasons[status] ?? "Status")\r\n"
        var allHeaders = headers
        allHeaders["Content-Length"] = String(body.count)
        allHeaders["Connection"] = keepAlive ? "keep-alive" : "close"
        for (name, value) in allHeaders.sorted(by: { $0.key < $1.key }) {
            head += "\(name): \(value)\r\n"
        }
        head += "\r\n"
        var data = Data(head.utf8)
        data.append(body)
        return data
    }
}
