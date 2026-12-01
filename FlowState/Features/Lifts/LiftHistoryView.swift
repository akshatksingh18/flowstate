import SwiftUI

/// An exercise's earlier sessions, newest first: every set, warm-ups as W, the best one marked.
struct LiftHistoryView: View {
    let exercise: LiftExercise
    let sessions: [LiftProgress.Session]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if sessions.isEmpty {
                    Text("No earlier session of this exercise with the same load type and unit yet.")
                        .foregroundStyle(Theme.text2).listRowBackground(Theme.surface)
                }
                ForEach(sessions.indices, id: \.self) { index in
                    let session = sessions[index]
                    Section {
                        ForEach(session.exercise.sets.indices, id: \.self) { number in
                            let set = session.exercise.sets[number]
                            HStack(spacing: 12) {
                                Text(LiftText.number(set, in: session.exercise)).foregroundStyle(Theme.text2).frame(minWidth: 24, alignment: .leading)
                                Text(LiftText.set(set, mode: exercise.loadMode))
                                if let left = set.repsLeft {
                                    Text(LiftText.left(left)).font(.caption).foregroundStyle(Theme.text2)
                                }
                                Spacer(minLength: 8)
                                if set.id == session.best.id {
                                    Text("Best set").font(.caption).foregroundStyle(Theme.accent)
                                }
                            }
                            .font(Theme.number(15, weight: .regular))
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text(LiftText.when(session.date, now: .now).capitalizedFirst).textCase(nil)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .flowPage()
            .navigationTitle(exercise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
