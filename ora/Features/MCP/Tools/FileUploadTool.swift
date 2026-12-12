import Foundation
import UniformTypeIdentifiers

@MainActor
enum FileUploadTool {
    static let maxFileBytes = 50 * 1024 * 1024

    // Tool `file_upload`: reads local files and puts them into a file input found by ref.
    static func fileUpload(_ context: ToolContext) async throws -> [ToolContent] {
        guard let reference = context.arguments.string("ref") else { throw AgentError("ref is required.") }
        let paths = (context.arguments.values["paths"] as? [Any])?.compactMap { $0 as? String } ?? []
        guard !paths.isEmpty else { throw AgentError("paths must list at least one absolute file path.") }
        let files = try paths.map(readFile)
        let page = try await PageTools.ownedPage(context).page
        let result = try await AgentScripts.run("file_upload", arguments: ["ref": reference, "files": files], on: page)
        return [.text(AgentScripts.text(result, empty: "Set \(paths.count) file(s) on \(reference)."))]
    }

    // Reads one file into the name, type, date and base64 bytes the page script needs.
    static func readFile(_ path: String) throws -> [String: Any] {
        guard path.hasPrefix("/") else { throw AgentError("\(path) is not an absolute path.") }
        let url = URL(fileURLWithPath: path)
        let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey])
        guard let values, values.isRegularFile == true else { throw AgentError("\(path) is not a file.") }
        guard (values.fileSize ?? 0) <= maxFileBytes else {
            throw AgentError("\(path) is larger than 50 MB, the most file_upload sends.")
        }
        guard let data = try? Data(contentsOf: url) else { throw AgentError("Ora could not read \(path).") }
        let modified = values.contentModificationDate ?? Date()
        return [
            "name": url.lastPathComponent,
            "type": UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream",
            "lastModified": Int(modified.timeIntervalSince1970 * 1000),
            "data": data.base64EncodedString()
        ]
    }
}
