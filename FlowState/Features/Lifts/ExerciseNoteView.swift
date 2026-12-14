import SwiftUI

/// Writing, changing or deleting a note: an exercise's, shown under its name whenever it comes up in
/// any workout, or a split workout's, with its own placeholder and footer.
struct ExerciseNoteView: View {
    let name: String
    let current: String?
    let placeholder: String
    /// Under the field; nil says where an exercise's note shows.
    let footer: String?
    /// Saves the text, empty to delete; true closes the sheet.
    let onSave: (String) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var text: String
    @FocusState private var focused: Bool

    init(name: String, current: String?, placeholder: String = "Seat height, grip, how a joint felt", footer: String? = nil,
         onSave: @escaping (String) -> Bool) {
        self.name = name
        self.current = current
        self.placeholder = placeholder
        self.footer = footer
        self.onSave = onSave
        _text = State(initialValue: current ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField(placeholder, text: $text, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focused)
                        .onChange(of: text) { _, typed in
                            if typed.count > ExerciseNote.maxLength { text = String(typed.prefix(ExerciseNote.maxLength)) }
                        }
                } footer: {
                    Text(footer ?? "Shows under \(name) the next time it comes up, in any workout.").foregroundStyle(Theme.text2)
                }
                if current != nil {
                    Section {
                        Button("Delete note", role: .destructive) { save("") }
                    }
                }
            }
            .navigationTitle("Note")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(text) }
                        .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && current == nil)
                }
            }
            .onAppear { focused = current == nil }
        }
        .preferredColorScheme(.dark)
    }

    private func save(_ text: String) {
        if onSave(text) { dismiss() } else { Haptics.refused() }
    }
}
