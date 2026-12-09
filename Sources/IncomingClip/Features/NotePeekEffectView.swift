import SwiftUI

struct NotePeekEffectView: View {
    let onTextChange: (String) -> Void
    @State private var text = ""

    var body: some View {
        IncomingNotesView(
            initialText: "",
            externalText: Binding(get: { text }, set: update),
            usesPlainPresentation: false
        )
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Text("Shared with the performer")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .background(Color.black)
        }
        .preferredColorScheme(.dark)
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
