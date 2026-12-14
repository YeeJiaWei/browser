import SwiftUI

struct SpaceIconCard: View {
    let container: TabContainer
    let onSave: (_ id: UUID, _ name: String, _ emoji: String, _ colorHex: String?) -> Void

    @State private var name = ""
    @State private var emoji = ""

    var body: some View {
        SettingsCard(header: "Profile Icon") {
            HStack(alignment: .center, spacing: 16) {
                SpaceAvatar(container: container, size: 44)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        TextField("Emoji", text: $emoji)
                            .frame(width: 56)
                            .onSubmit { save() }
                        TextField("Space name", text: $name)
                            .onSubmit { save() }
                    }
                    .textFieldStyle(.roundedBorder)

                    HStack(spacing: 6) {
                        ForEach(SpaceIconPalette.colors, id: \.hex) { color in
                            swatch(color)
                        }
                    }
                }
            }
        }
        .onAppear {
            name = container.name
            emoji = container.emoji
        }
    }

    // Draws one colour choice; a click saves it as the space's colour.
    private func swatch(_ color: (name: String, hex: String)) -> some View {
        let isChosen = SpaceIconPalette.entry(for: container).hex == color.hex
        return Button {
            save(colorHex: color.hex)
        } label: {
            Circle()
                .fill(Color(hex: color.hex))
                .frame(width: 20, height: 20)
                .overlay {
                    if isChosen {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
        }
        .buttonStyle(.plain)
        .help(color.name.capitalized)
    }

    // Saves the typed name and emoji, keeping the current colour unless one is given.
    private func save(colorHex: String? = nil) {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let finalName = trimmedName.isEmpty ? container.name : trimmedName
        let finalEmoji = emoji.isEmpty ? ContainerConstants.defaultEmoji : String(emoji.prefix(2))
        onSave(container.id, finalName, finalEmoji, colorHex ?? container.colorHex)
        name = finalName
        emoji = finalEmoji
    }
}
