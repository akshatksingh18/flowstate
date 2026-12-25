import SwiftUI

/// Swapping an exercise for today only: ones done before that work the same main muscle, each with
/// its own last time, then every exercise. The split keeps the planned one.
struct SwapExerciseView: View {
    let exercise: LiftExercise
    let choices: [LiftSwap.Choice]
    let doneBefore: [LiftSplit.Exercise]
    let finished: [LiftWorkout]
    /// Swaps it in; true closes the sheet.
    let onSwap: (LiftSplit.Exercise) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var browsing = false

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if let usual = choices.first, usual.preferred {
                        Section("Your usual alternative") {
                            Button { swap(usual.exercise) } label: {
                                RowView(item: RowItem(usual.exercise.name, sub: Self.detail(usual)))
                            }.buttonStyle(.plain).listRowInsets(RowView.listInsets)
                        }
                    }
                    if choices.contains(where: { !$0.preferred }) {
                        Section {
                            ForEach(choices.indices.filter { !choices[$0].preferred }, id: \.self) { index in
                                let choice = choices[index]
                                Button { swap(choice.exercise) } label: {
                                    RowView(item: RowItem(choice.exercise.name, sub: Self.detail(choice)))
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(RowView.listInsets)
                            }
                        } header: {
                            Text("Same main muscle")
                        }
                    }
                    Section {
                        Button { browsing = true } label: { Label("All exercises", systemImage: "list.bullet") }
                    } footer: {
                        Text(choices.isEmpty
                             ? "Nothing done before works the same main muscle. Pick from every exercise. Your split stays as it is."
                             : "Today only, in place of \(exercise.name). Your split stays as it is.")
                            .foregroundStyle(Theme.text2)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .flowPage()
            .navigationTitle("Swap for today")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .sheet(isPresented: $browsing) {
                AddExerciseView(doneBefore: doneBefore, finished: finished, action: "Swap", title: "Swap for today") { choice in
                    let swapped = onSwap(choice)
                    if swapped { dismiss() }
                    return swapped
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    /// "Last time 135 × 8 lb, Nov 12", or "Not done yet".
    static func detail(_ choice: LiftSwap.Choice, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard let last = choice.last else { return "Not done yet" }
        let set = LiftText.setWithUnit(last.best, mode: choice.exercise.loadMode, unit: choice.exercise.unit, locale: locale)
        return "Last time \(set), \(Format.shortDate(Day(last.date, calendar: calendar), calendar: calendar, locale: locale))"
    }

    private func swap(_ choice: LiftSplit.Exercise) {
        if onSwap(choice) { dismiss() }
    }
}
