import Foundation

enum HTTPParseResult: Equatable {
    case incomplete
    case request(HTTPRequest, consumed: Int)
    case failure(status: Int, reason: String)
}
