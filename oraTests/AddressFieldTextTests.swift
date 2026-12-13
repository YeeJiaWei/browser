import Foundation
@testable import Ora
import Testing

struct AddressFieldTextTests {
    @Test func blankTabShowsEmptyText() {
        #expect(AddressFieldText.editingText(for: URL(string: "about:blank")!).isEmpty)
    }

    @Test func normalTabShowsItsURL() {
        let url = URL(string: "https://example.com/a?b=1")!
        #expect(AddressFieldText.editingText(for: url) == "https://example.com/a?b=1")
    }
}
