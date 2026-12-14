import SwiftUI

enum SpaceIconPalette {
    static let colors: [(name: String, hex: String)] = [
        ("blue", "#3B82F6"), ("red", "#EF4444"), ("orange", "#F97316"), ("yellow", "#EAB308"),
        ("green", "#22C55E"), ("teal", "#14B8A6"), ("purple", "#A855F7"), ("pink", "#EC4899"),
        ("gray", "#6B7280")
    ]

    // Returns the palette entry of a space: its chosen colour, else one picked from its id.
    static func entry(for container: TabContainer) -> (name: String, hex: String) {
        if let hex = container.colorHex, let chosen = colors.first(where: { $0.hex == hex }) {
            return chosen
        }
        let seed = container.id.uuid.0
        return colors[Int(seed) % (colors.count - 1)]
    }

    // Describes a space's icon in words, for the MCP tools.
    static func describe(_ container: TabContainer) -> String {
        "\(entry(for: container).name) \(SpaceAvatar.symbol(for: container))"
    }
}

struct SpaceAvatar: View {
    let container: TabContainer
    var size: CGFloat = 16

    var body: some View {
        Text(Self.symbol(for: container))
            .font(.system(size: size * 0.6, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background(Color(hex: SpaceIconPalette.entry(for: container).hex), in: .circle)
    }

    // Returns the emoji of a space, or the first letter of its name when it has the default emoji.
    static func symbol(for container: TabContainer) -> String {
        guard container.emoji == ContainerConstants.defaultEmoji || container.emoji.isEmpty else {
            return container.emoji
        }
        return container.name.first.map { String($0).uppercased() } ?? "•"
    }
}
