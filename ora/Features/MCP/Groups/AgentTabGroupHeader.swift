import SwiftUI

struct AgentTabGroupHeader: View {
    let group: AgentTabGroup
    let tabCount: Int
    let onToggle: () -> Void
    let onClose: () -> Void

    @Environment(\.theme) private var theme
    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(AgentGroupPalette.color(at: group.colorIndex))
                .frame(width: 8, height: 8)
                .frame(width: 12)

            Text(group.label)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(theme.foreground)
                .lineLimit(1)

            Text("\(tabCount)")
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            Spacer()

            if isHovering {
                ActionButton(icon: "xmark", color: .secondary, action: onClose).help("Close Group")
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.secondary)
                .rotationEffect(.degrees(group.isCollapsed ? 0 : 90))
                .frame(width: 12, height: 12)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(isHovering ? theme.activeTabBackground.opacity(0.1) : .clear, in: .rect(cornerRadius: 10))
        .contentShape(ConditionallyConcentricRectangle(cornerRadius: 10))
        .onTapGesture(perform: onToggle)
        .onHover { isHovering = $0 }
        .geometryGroup()
    }
}
