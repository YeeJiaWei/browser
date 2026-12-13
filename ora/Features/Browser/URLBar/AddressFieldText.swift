import Foundation

enum AddressFieldText {
    // Text the address field holds in editing mode for a tab's URL; blank tabs start empty.
    static func editingText(for url: URL) -> String {
        url.absoluteString == "about:blank" ? "" : url.absoluteString
    }
}
