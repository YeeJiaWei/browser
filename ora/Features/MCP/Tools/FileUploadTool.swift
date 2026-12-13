import Foundation
import UniformTypeIdentifiers

@MainActor
enum FileUploadTool {
    static let maxFiles = 20
    static let maxTotalBytes = 64 * 1024 * 1024
    static let blockedHomeFolders = [".ora-mcp", ".ssh", ".aws", ".gnupg", ".config", "Library"]
    static let blockedSystemFolders = ["/etc", "/private/etc"]

    // Tool `file_upload`: reads local files and puts them into a file input found by ref.
    static func fileUpload(_ context: ToolContext) async throws -> [ToolContent] {
        guard let reference = context.arguments.string("ref") else { throw AgentError("ref is required.") }
        let paths = (context.arguments.values["paths"] as? [Any])?.compactMap { $0 as? String } ?? []
        guard !paths.isEmpty else { throw AgentError("paths must list at least one absolute file path.") }
        let files = try readFiles(paths)
        let owned = try await PageTools.ownedPage(context)
        let page = owned.page
        await PageTools.showCursorOnRef(reference, owned: owned, context: context)
        let result = try await AgentScripts.run("file_upload", arguments: ["ref": reference, "files": files], on: page)
        return [.text(AgentScripts.text(result, empty: "Set \(paths.count) file(s) on \(reference)."))]
    }

    // Checks every path first, then reads each file once within the count and total size limits.
    static func readFiles(_ paths: [String], home: String = NSHomeDirectory()) throws -> [[String: Any]] {
        guard paths.count <= maxFiles else { throw AgentError("file_upload sends at most \(maxFiles) files per call.") }
        let urls = try paths.map { try allowedURL($0, home: home) }
        var remaining = maxTotalBytes
        var files: [[String: Any]] = []
        for (path, url) in zip(paths, urls) {
            let file = try readFile(path, at: url, byteLimit: remaining)
            remaining -= file.byteCount
            files.append(file.fields)
        }
        return files
    }

    // Returns the file URL of an absolute path with symbolic links resolved, or throws when the path is off limits.
    static func allowedURL(_ path: String, home: String) throws -> URL {
        guard path.hasPrefix("/") else { throw AgentError("\(path) is not an absolute path.") }
        let url = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard !isBlocked(url.path, home: home) else {
            throw AgentError("file_upload does not send files from \(blockedFolderNames).")
        }
        return url
    }

    // Tells whether a resolved path is inside a folder that file_upload never reads (case-insensitive, as the disk is).
    static func isBlocked(_ resolvedPath: String, home: String) -> Bool {
        let homePath = URL(fileURLWithPath: home).resolvingSymlinksInPath().path
        let roots = blockedHomeFolders.map { "\(homePath)/\($0)" } + blockedSystemFolders
        let path = resolvedPath.lowercased()
        return roots.contains { root in
            let lowered = root.lowercased()
            return path == lowered || path.hasPrefix(lowered + "/")
        }
    }

    // Reads one regular file once and checks the size of the bytes read against the limit left.
    private static func readFile(_ path: String, at url: URL, byteLimit: Int) throws -> (fields: [String: Any], byteCount: Int) {
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .contentModificationDateKey])
        guard let values, values.isRegularFile == true else { throw AgentError("\(path) is not a file.") }
        guard let handle = try? FileHandle(forReadingFrom: url) else { throw AgentError("Ora could not read \(path).") }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: byteLimit + 1) else { throw AgentError("Ora could not read \(path).") }
        guard data.count <= byteLimit else {
            throw AgentError("The files are larger than 64 MB in total, the most file_upload sends.")
        }
        let modified = values.contentModificationDate ?? Date()
        let fields: [String: Any] = [
            "name": url.lastPathComponent,
            "type": UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream",
            "lastModified": Int(modified.timeIntervalSince1970 * 1000),
            "data": data.base64EncodedString()
        ]
        return (fields, data.count)
    }

    private static var blockedFolderNames: String {
        (blockedHomeFolders.map { "~/\($0)" } + blockedSystemFolders).joined(separator: ", ")
    }
}
