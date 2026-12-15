import SwiftUI

struct NewTabButton: View {
    let addNewTab: () -> Void

    @State private var isHovering = false
    @Environment(\.theme) private var theme

    var body: some View {
        Button(action: addNewTab) {
            Image(systemName: "plus")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .frame(width: 24, height: 24)
                .background(isHovering ? theme.activeTabBackground.opacity(0.1) : .clear, in: .rect(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .help("New Tab")
        .padding(.leading, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
