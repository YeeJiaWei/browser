import SwiftUI

enum AgentGroupPalette {
    static let colors: [Color] = [.blue, .red, .orange, .yellow, .green, .teal, .purple, .pink]

    // Returns the colour of a palette index.
    static func color(at index: Int) -> Color {
        colors[index % colors.count]
    }

    // Returns the text colour that reads on a palette colour: black on the light ones.
    static func labelColor(at index: Int) -> Color {
        [Color.yellow, .orange, .teal].contains(color(at: index)) ? .black : .white
    }
}
