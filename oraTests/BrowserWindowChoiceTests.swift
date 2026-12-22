@testable import Ora
import Testing

struct BrowserWindowChoiceTests {
    @Test func skipsWindowsThatAreNotBrowserWindows() {
        let order = BrowserWindowChoice.frontToBack(stack: ["settings", "a", "b"], browsers: ["a", "b"], minimized: [])

        #expect(order == ["a", "b"])
    }

    @Test func putsMinimisedWindowsLast() {
        let order = BrowserWindowChoice.frontToBack(stack: ["a", "b"], browsers: ["a", "b"], minimized: ["a"])

        #expect(order == ["b", "a"])
    }

    @Test func returnsNothingWhenOnlyOtherWindowsAreOpen() {
        #expect(BrowserWindowChoice.frontToBack(stack: ["settings", "passwords"], browsers: [], minimized: []).isEmpty)
    }
}
