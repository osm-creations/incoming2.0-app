import SwiftUI

struct NotePeekEffectView: View {
    let onTextChange: (String) -> Void

    @State private var text = ""
    @State private var created = Date()
    @State private var largeType = false
    @FocusState private var isEditing: Bool

    private let accent = Color(red: 0.48, green: 0.78, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "note.text")
                    .font(.title2)
                    .foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Notes").font(.headline)
                    Text("Shared with the performer")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                if isEditing {
                    Button("Done") { isEditing = false }
                        .font(.headline)
                        .foregroundStyle(accent)
                        .frame(minHeight: 44)
                }
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 58)
            Divider()
            Text(created.formatted(date: .long, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 24)
                .padding(.top, 18)
            TextEditor(text: Binding(get: { text }, set: update))
                .accessibilityLabel("Note")
                .font(largeType ? .title2 : .body)
                .scrollContentBackground(.hidden)
                .focused($isEditing)
                .padding(.horizontal, 19)
                .padding(.top, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(spacing: 0) {
                Button { largeType.toggle() } label: {
                    Text("Aa").font(.title3)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Change text size")
                Spacer(minLength: 0)
                Button {
                    update(text + (text.isEmpty || text.hasSuffix("\n") ? "" : "\n") + "☐ ")
                    isEditing = true
                } label: {
                    Image(systemName: "checklist")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("Checklist")
                Spacer(minLength: 0)
                passiveTool("tablecells", label: "Table")
                Spacer(minLength: 0)
                passiveTool("paperclip", label: "Attachment")
                Spacer(minLength: 0)
                passiveTool("pencil.tip", label: "Drawing")
                Spacer(minLength: 0)
                ShareLink(item: text) {
                    Image(systemName: "square.and.arrow.up")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .disabled(text.isEmpty)
                .accessibilityLabel("Share note")
            }
            .padding(.horizontal, 16)
            .tint(accent)
            .background(.thinMaterial)
        }
        .tint(accent)
        .foregroundStyle(.white)
        .background(Color(red: 0.06, green: 0.075, blue: 0.10).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func passiveTool(_ icon: String, label: String) -> some View {
        Button {} label: {
            Image(systemName: icon).frame(minWidth: 44, minHeight: 44)
        }
        .accessibilityLabel(label)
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
