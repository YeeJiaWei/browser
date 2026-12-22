import Foundation

enum BrowserWindowChoice {
    // Orders the browser windows by how close to the front they are, with minimised windows last.
    static func frontToBack<ID: Hashable>(stack: [ID], browsers: Set<ID>, minimized: Set<ID>) -> [ID] {
        let ordered = stack.filter(browsers.contains)
        return ordered.filter { !minimized.contains($0) } + ordered.filter(minimized.contains)
    }
}
