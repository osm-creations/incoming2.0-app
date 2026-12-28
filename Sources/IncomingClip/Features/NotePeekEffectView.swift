import SwiftUI

struct NotePeekEffectView: View {
    let usesPlainPresentation: Bool
    let onMenu: (() -> Void)?
    let onTextChange: (String) -> Void
    @State private var text = ""
    @State private var opened = false

    var body: some View {
        if opened {
            IncomingNotesView(
                initialText: "",
                externalText: Binding(get: { text }, set: update),
                onBack: onMenu,
                usesPlainPresentation: usesPlainPresentation
            )
        } else {
            VStack(spacing: 16) {
                Image(systemName: "note.text")
                    .font(.largeTitle)
                    .foregroundStyle(IncomingTheme.accent)
                    .accessibilityHidden(true)
                Text("The performer can see your edits as you type.")
                    .multilineTextAlignment(.center)
                Button("Open Shared Note") { opened = true }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                if let onMenu { Button("Back to Menu", action: onMenu) }
            }
            .frame(maxWidth: 320)
            .padding(24)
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
        onTextChange(value)
    }
}
