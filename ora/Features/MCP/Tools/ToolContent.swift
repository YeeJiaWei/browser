import Foundation

enum ToolContent {
    case text(String)
    case image(base64: String, mimeType: String)

    var json: [String: Any] {
        switch self {
        case let .text(text):
            ["type": "text", "text": text]
        case let .image(base64, mimeType):
            ["type": "image", "data": base64, "mimeType": mimeType]
        }
    }
}
