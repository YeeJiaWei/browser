import Foundation

struct ServerInfo: Codable, Equatable {
    let port: UInt16
    let pid: Int32
    let token: String
    let version: String
}
