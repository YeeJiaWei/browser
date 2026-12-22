import Foundation

// Keeps the remembered window frame in the format of NSWindow's own frame autosave.
struct BrowserWindowFrameStore {
    private let defaults: UserDefaults
    private let key: String

    init(defaults: UserDefaults = .standard, name: String = "ora.browserWindow") {
        self.defaults = defaults
        key = "NSWindow Frame \(name)"
    }

    // Returns the remembered frame, or nothing when it is missing or too small to use.
    func load() -> CGRect? {
        let numbers = (defaults.string(forKey: key) ?? "").split(separator: " ").compactMap { Double($0) }
        guard numbers.count >= 4 else { return nil }
        let frame = CGRect(x: numbers[0], y: numbers[1], width: numbers[2], height: numbers[3])
        return BrowserWindowPlacement.isWorthKeeping(frame) ? frame : nil
    }

    // Remembers a frame unless it is too small to use.
    func save(_ frame: CGRect, screen: CGRect) {
        guard BrowserWindowPlacement.isWorthKeeping(frame) else { return }
        let numbers = [frame, screen].flatMap { [$0.minX, $0.minY, $0.width, $0.height] }
        defaults.set(numbers.map { String(Int($0.rounded())) }.joined(separator: " ") + " ", forKey: key)
    }
}
