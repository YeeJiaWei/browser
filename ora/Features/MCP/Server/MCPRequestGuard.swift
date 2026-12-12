import Foundation

struct MCPRequestGuard {
    let token: String
    let port: UInt16

    // Returns the refusal for a request that fails the Origin, Host or token check, or nil.
    func rejection(for request: HTTPRequest) -> HTTPResponse? {
        if request.header("origin") != nil {
            return .text("Requests with an Origin header are refused.", status: 403)
        }
        guard let host = request.header("host"), isAllowedHost(host) else {
            return .text("Host must be 127.0.0.1:\(port) or localhost:\(port).", status: 403)
        }
        guard let presented = bearerToken(request.header("authorization")),
              Self.constantTimeEquals(presented, token)
        else {
            return .text("A valid Authorization: Bearer token is required.", status: 401)
        }
        return nil
    }

    // Tells whether the Host header names this server on the loopback address.
    func isAllowedHost(_ host: String) -> Bool {
        let value = host.lowercased()
        return value == "127.0.0.1:\(port)" || value == "localhost:\(port)"
    }

    // Returns the token of a "Bearer <token>" Authorization header.
    func bearerToken(_ header: String?) -> String? {
        guard let header else { return nil }
        let parts = header.split(separator: " ", maxSplits: 1)
        guard parts.count == 2, parts[0].lowercased() == "bearer" else { return nil }
        return parts[1].trimmingCharacters(in: .whitespaces)
    }

    // Compares two strings in time that does not depend on where they differ.
    static func constantTimeEquals(_ lhs: String, _ rhs: String) -> Bool {
        let left = Array(lhs.utf8)
        let right = Array(rhs.utf8)
        guard left.count == right.count else { return false }
        var difference: UInt8 = 0
        for index in left.indices {
            difference |= left[index] ^ right[index]
        }
        return difference == 0
    }
}
