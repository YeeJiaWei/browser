import Darwin
import Foundation
@testable import Ora
import Testing

struct MCPServerIdentityTests {
    private func openListener() throws -> (fd: Int32, port: UInt16) {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        try #require(fd >= 0)
        var address = sockaddr_in()
        address.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bound = withUnsafePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        try #require(bound == 0 && listen(fd, 1) == 0)
        var bound2 = sockaddr_in()
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &bound2) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &length) }
        }
        return (fd, UInt16(bigEndian: bound2.sin_port))
    }

    @Test func convertsNetworkOrderPortsToHostOrder() {
        #expect(ServerIdentity.hostPort(fromNetworkOrder: Int32(UInt16(47810).byteSwapped)) == 47810)
    }

    @Test func listensChecksTheListOfPorts() {
        #expect(ServerIdentity.listens(ports: [80, 47810], on: 47810))
        #expect(!ServerIdentity.listens(ports: [80], on: 47810))
        #expect(!ServerIdentity.listens(ports: [], on: 47810))
    }

    @Test func comparesPathsAfterResolvingSymbolicLinks() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let target = directory.appendingPathComponent("real")
        let link = directory.appendingPathComponent("link")
        try Data().write(to: target)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        #expect(ServerIdentity.isSamePath(link.path, target.path))
        #expect(!ServerIdentity.isSamePath(directory.appendingPathComponent("other").path, target.path))
    }

    @Test func findsThePortOfAListeningSocketOfTheProcess() throws {
        let listener = try openListener()
        defer { close(listener.fd) }
        #expect(ServerIdentity.listeningPorts(pid: getpid()).contains(listener.port))
    }

    @Test func verifiesOnlyAServerThatListensOnItsPort() throws {
        let listener = try openListener()
        defer { close(listener.fd) }
        let own = ServerInfo(port: listener.port, pid: getpid(), token: "t", version: "1")
        #expect(ServerIdentity.verify(own))
        #expect(!ServerIdentity.verify(ServerInfo(port: listener.port &+ 1, pid: getpid(), token: "t", version: "1")))
        #expect(!ServerIdentity.verify(ServerInfo(port: listener.port, pid: 0, token: "t", version: "1")))
        #expect(!ServerIdentity.verify(ServerInfo(port: listener.port, pid: 1, token: "t", version: "1")))
    }
}
