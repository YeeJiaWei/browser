import Foundation

struct PageViewport: Equatable {
    let width: Double
    let height: Double
    let dpr: Double
    let scrollX: Double
    let scrollY: Double

    // Reads the viewport size, device pixel ratio and scroll offset of a page.
    @MainActor
    static func read(_ page: AgentPage) async throws -> PageViewport {
        let script = "[window.innerWidth, window.innerHeight, window.devicePixelRatio || 1, window.scrollX, window.scrollY]"
        let values = try await page.evaluate(script, in: .isolated) as? [Any] ?? []
        let number = { (index: Int) in index < values.count ? (values[index] as? NSNumber)?.doubleValue ?? 0 : 0 }
        let viewport = PageViewport(width: number(0), height: number(1), dpr: number(2), scrollX: number(3), scrollY: number(4))
        guard viewport.width > 0, viewport.height > 0, viewport.dpr > 0 else {
            throw AgentError("The page has no viewport size yet. Wait for it to load and try again.")
        }
        return viewport
    }
}
