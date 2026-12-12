import Foundation
@testable import Ora
import Testing

@MainActor
struct MCPUploadAndSchemeTests {
    private let home = "/Users/someone"

    @Test func allowsOnlyHttpHttpsAndAboutBlank() throws {
        #expect(try URLNormalizer.allowedURL("example.com").scheme == "https")
        #expect(try URLNormalizer.allowedURL("HTTP://a.test").absoluteString == "HTTP://a.test")
        #expect(try URLNormalizer.allowedURL("localhost:8000/x").scheme == "https")
        #expect(try URLNormalizer.allowedURL("").absoluteString == "about:blank")
        #expect(try URLNormalizer.allowedURL("about:blank").absoluteString == "about:blank")
        for text in ["file:///etc/hosts", "javascript:alert(1)", "data:text/html,x", "ftp://a.test", "about:config", "ora://x"] {
            #expect(throws: AgentError.self) { try URLNormalizer.allowedURL(text) }
        }
    }

    @Test func refusalNamesTheAllowedSchemes() {
        #expect(throws: AgentError("The \"file\" scheme is not allowed. Use http, https or about:blank.")) {
            try URLNormalizer.allowedURL("file:///etc/hosts")
        }
    }

    @Test func blocksSensitiveFolders() {
        for path in [
            "/Users/someone/.ssh/id_rsa", "/Users/someone/.ora-mcp/server.json", "/Users/someone/.aws/credentials",
            "/Users/someone/.gnupg/x", "/Users/someone/.config/a/b", "/Users/someone/Library/Cookies/x",
            "/etc/hosts", "/private/etc/passwd", "/Users/someone/.SSH/known_hosts", "/etc"
        ] {
            #expect(FileUploadTool.isBlocked(path, home: home), "\(path)")
        }
        for path in ["/Users/someone/Documents/a.txt", "/Users/someone/.sshx/a", "/Users/someone2/.ssh/a", "/tmp/a", "/etcetera/a"] {
            #expect(!FileUploadTool.isBlocked(path, home: home), "\(path)")
        }
    }

    @Test func resolvesSymbolicLinksBeforeTheCheck() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let secret = directory.appendingPathComponent(".ssh")
        try FileManager.default.createDirectory(at: secret, withIntermediateDirectories: true)
        try Data("k".utf8).write(to: secret.appendingPathComponent("key"))
        let link = directory.appendingPathComponent("innocent")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: secret.appendingPathComponent("key"))
        #expect(throws: AgentError.self) { try FileUploadTool.allowedURL(link.path, home: directory.path) }
        #expect(throws: AgentError.self) { try FileUploadTool.allowedURL("relative.txt", home: directory.path) }
    }

    @Test func readsAllowedFilesAndLimitsTheCount() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("a.txt")
        try Data("hello".utf8).write(to: file)
        let files = try FileUploadTool.readFiles([file.path], home: "/Users/nobody")
        #expect(files.first?["name"] as? String == "a.txt")
        #expect(files.first?["data"] as? String == Data("hello".utf8).base64EncodedString())
        let tooMany = Array(repeating: file.path, count: FileUploadTool.maxFiles + 1)
        #expect(throws: AgentError.self) { try FileUploadTool.readFiles(tooMany, home: "/Users/nobody") }
    }
}
