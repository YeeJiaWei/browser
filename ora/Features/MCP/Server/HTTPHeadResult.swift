import Foundation

enum HTTPHeadResult: Equatable {
    case incomplete
    case head(HTTPRequest, bodyStart: Int, bodyLength: Int)
    case failure(status: Int, reason: String)
}
