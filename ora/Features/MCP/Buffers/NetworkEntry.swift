import Foundation

struct NetworkEntry: Equatable {
    var requestID = ""
    var method = ""
    var url = ""
    var status: Int?
    var kind = ""
    var failure: String?
    var finished = false
}
