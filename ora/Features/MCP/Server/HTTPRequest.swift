import Foundation

struct HTTPRequest: Equatable {
    let method: String
    let target: String
    let headers: [String: String]
    let body: Data

    var path: String {
        target.split(separator: "?", maxSplits: 1).first.map(String.init) ?? target
    }

    var wantsClose: Bool {
        header("connection")?.lowercased() == "close"
    }

    // Returns the value of a header, matched without case.
    func header(_ name: String) -> String? {
        headers[name.lowercased()]
    }
}
