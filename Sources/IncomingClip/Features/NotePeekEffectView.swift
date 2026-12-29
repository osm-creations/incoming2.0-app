import SwiftUI

struct NotePeekEffectView: View {
    let usesPlainPresentation: Bool
    let onMenu: (() -> Void)?
    let onNoteChange: (String, NoteDrawing?) -> Void
    @State private var text = ""
    @State private var drawing: NoteDrawing?
    @State private var sharing = false

    var body: some View {
        IncomingNotesView(
            initialText: "",
            externalText: Binding(get: { text }, set: update),
            onBack: onMenu,
            peek: NotePeekControls(
                drawing: Binding(get: { drawing }, set: updateDrawing),
                sharing: Binding(get: { sharing }, set: updateSharing)
            ),
            usesPlainPresentation: usesPlainPresentation
        )
    }

    private func updateSharing(_ enabled: Bool) {
        guard enabled != sharing else { return }
        sharing = enabled
        onNoteChange(enabled ? text : "", enabled ? drawing : nil)
    }

    private func updateDrawing(_ value: NoteDrawing?) {
        drawing = value
        if sharing { onNoteChange(text, value) }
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
        if sharing { onNoteChange(value, drawing) }
    }
}
