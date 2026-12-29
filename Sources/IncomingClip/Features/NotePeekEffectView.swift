import SwiftUI

struct NotePeekEffectView: View {
    let usesPlainPresentation: Bool
    let onMenu: (() -> Void)?
    let onTextChange: (String) -> Void
    @State private var text = ""
    @State private var sharing = false

    var body: some View {
        VStack(spacing: 0) {
            IncomingNotesView(
                initialText: "",
                externalText: Binding(get: { text }, set: update),
                onBack: onMenu,
                usesPlainPresentation: usesPlainPresentation
            )
            Toggle("Share edits with performer", isOn: $sharing)
                .font(.subheadline)
                .tint(IncomingTheme.accent)
                .padding(.horizontal, 22)
                .frame(minHeight: 44)
                .onChange(of: sharing) { _, enabled in
                    onTextChange(enabled ? text : "")
                }
        }
    }

    private func update(_ newValue: String) {
        // D1 API validates the number of UTF-16 code units. Keep whole characters.
        var value = newValue
        if value.utf16.count > 4000 {
            value = ""
            var count = 0
            for character in newValue {
                let width = character.utf16.count
                guard count + width <= 4000 else { break }
                value.append(character)
                count += width
            }
        }
        guard value != text else { return }
        text = value
        if sharing { onTextChange(value) }
    }
}
