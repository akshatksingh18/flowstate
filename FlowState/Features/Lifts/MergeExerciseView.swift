import SwiftUI

/// Merges one exercise into another logged the same way: every session and split entry of the
/// source takes the target's name, so its sets join the target's trend, records and note
/// (`LiftMerge`). Asks before it changes anything.
struct MergeExerciseView: View {
    let data: ScreenData
    let source: LiftLibrary.Entry
    let targets: [LiftLibrary.Entry]
    /// Called after a merge saved.
    let done: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var picked: LiftLibrary.Entry?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Every session of \(source.exercise.name) (\(LiftText.count(source.sessions.count, "session", "sessions"))) takes the name you pick, and its sets join that exercise's trend, records and note. It can't be undone.")
                        .font(Theme.font(14)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .listRowBackground(Theme.surface)
                Section {
                    ForEach(shown) { target in
                        Button { picked = target } label: {
                            RowView(item: RowItem(target.exercise.name, sub: LiftText.libraryLine(target, now: .now)))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    if shown.isEmpty {
                        Text(targets.isEmpty ? "No other exercise is logged the same way." : "No exercise matches.")
                            .foregroundStyle(Theme.text2)
                    }
                } footer: {
                    Text("Only exercises logged the same way (\(LiftText.mode(source.exercise.loadMode).lowercased()), \(source.exercise.unit.rawValue)) are listed, so no weight changes meaning.")
                        .foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
                if let error = data.error {
                    Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .listGutter()
            .flowPage()
            .searchable(text: $search, prompt: "Search")
            .navigationTitle("Merge into…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .confirmationDialog(picked.map { "Merge into \($0.exercise.name)?" } ?? "", isPresented: Binding(
                get: { picked != nil }, set: { if !$0 { picked = nil } }
            ), titleVisibility: .visible, presenting: picked) { target in
                Button("Merge \(LiftText.count(source.sessions.count, "session", "sessions"))", role: .destructive) { merge(into: target) }
            } message: { target in
                Text("\(source.exercise.name) becomes \(target.exercise.name) in every session and in your split. This can't be undone.")
            }
        }
    }

    private var shown: [LiftLibrary.Entry] {
        let wanted = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return wanted.isEmpty ? targets : targets.filter { $0.exercise.name.localizedCaseInsensitiveContains(wanted) }
    }

    private func merge(into target: LiftLibrary.Entry) {
        if data.mergeExercise(source.identity, into: target.identity) {
            Haptics.tick()
            done()
            dismiss()
        } else {
            Haptics.refused()
        }
    }
}
