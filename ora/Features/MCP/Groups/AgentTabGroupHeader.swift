import SwiftUI

struct AgentTabGroupHeader: View {
    let group: AgentTabGroup
    let tabCount: Int
    let onToggle: () -> Void
    let onClose: () -> Void

    @Environment(\.theme) private var theme
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Text(group.label)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                Text("\(tabCount)")
                    .font(.system(size: 10, weight: .medium))
                    .opacity(0.8)
            }
            .foregroundColor(AgentGroupPalette.labelColor(at: group.colorIndex))
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(groupColor, in: .capsule)

            Spacer()

            if isHovering {
                ActionButton(icon: "xmark", color: .secondary, action: onClose).help("Close Group")
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold))
                .foregroundColor(.secondary)
                .rotationEffect(.degrees(group.isCollapsed ? 0 : 90))
                .frame(width: 12, height: 12)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .onHover { isHovering = $0 }
        .geometryGroup()
    }

    private var groupColor: Color {
        AgentGroupPalette.color(at: group.colorIndex)
    }
}
