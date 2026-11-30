import SwiftUI

/// The finish summary before Done: the session's size, its records, each exercise against last
/// time, and the switch that saves it to Apple Health as a strength workout (off by default,
/// remembered).
struct LiftSummaryView: View {
    static let saveToHealthKey = "liftsSaveToHealth"

    let data: ScreenData
    let workout: LiftWorkout
    let finished: [LiftWorkout]

    @Environment(\.dismiss) private var dismiss
    @AppStorage(LiftSummaryView.saveToHealthKey) private var saveToHealth = false
    @AppStorage(RestAlerts.endsKey) private var restEnds: Double = 0
    @AppStorage(RestAlerts.lengthKey) private var restLength: Int = 0
    @State private var openedAt = Date.now

    var body: some View {
        let preview = LiftPlan.preview(workout, at: openedAt)
        let minutes = LiftText.minutes(from: preview.startedAt, to: preview.endedAt ?? openedAt)
        let records = LiftProgress.records(in: preview, earlier: finished)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(workout.splitName ?? "Session").font(.system(size: 22, weight: .bold))
                        Text("\(minutes) min · \(LiftText.count(preview.setCount, "set", "sets")) · \(LiftText.count(preview.exercises.count, "exercise", "exercises"))")
                            .font(.system(size: 14)).foregroundStyle(Theme.text2)
                    }
                    .padding(.vertical, 4)
                }
                if !records.isEmpty {
                    Section("Records") {
                        ForEach(records.indices, id: \.self) { index in
                            recordRow(records[index], in: preview)
                        }
                    }
                }
                let compared = comparisons(preview)
                if !compared.isEmpty {
                    Section("Against last time") {
                        ForEach(compared, id: \.exercise.id) { comparison in
                            comparisonRow(comparison)
                        }
                    }
                }
                Section {
                    Toggle(isOn: $saveToHealth) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Save to Apple Health")
                            Text("As a strength workout, \(minutes) min").font(.system(size: 12.5)).foregroundStyle(Theme.text2)
                        }
                    }
                    .tint(Theme.accent)
                } footer: {
                    Text("Off by default and remembered for next time. Only the start and end are saved; Apple's own readings stay the source for energy and heart rate.").foregroundStyle(Theme.text2)
                }
                Section {
                    Button { done() } label: {
                        Text("Done").font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .foregroundStyle(Color.black)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if let error = data.error {
                    Section { Text(error).font(.caption).foregroundStyle(Theme.red) }
                }
            }
            .listStyle(.insetGrouped)
            .flowPage()
            .navigationTitle("Finished")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Keep going") { dismiss() } }
            }
        }
    }

    // MARK: Rows

    private func recordRow(_ record: LiftProgress.Record, in preview: LiftWorkout) -> some View {
        let exercise = preview.exercises.first { $0.id == record.exerciseID }
        let mode = exercise?.loadMode ?? .total
        let unit = exercise?.unit.rawValue ?? ""
        let sub = switch record.kind {
        case .moreReps: "Most reps at \(LiftText.load(record.set.load)) \(unit)"
        case .moreLoad: "Heaviest for \(record.set.reps)"
        }
        return RowView(item: RowItem(exercise?.name ?? "Exercise", sub: sub, value: LiftText.set(record.set, mode: mode)))
    }

    private struct Comparison {
        let exercise: LiftExercise
        let today: LiftSet
        let last: LiftSet
        let verdict: String
    }

    private func comparisons(_ preview: LiftWorkout) -> [Comparison] {
        preview.exercises.compactMap { exercise in
            guard let last = LiftProgress.history(of: exercise, in: finished, excluding: workout.id).first,
                  let versus = LiftProgress.versusLast(exercise, last.exercise),
                  let today = LiftProgress.bestSet(exercise.sets) else { return nil }
            return Comparison(exercise: exercise, today: today, last: last.best, verdict: LiftPlan.verdictLabel(versus))
        }
    }

    private func comparisonRow(_ comparison: Comparison) -> some View {
        let mode = comparison.exercise.loadMode
        let colour: Color = switch comparison.verdict {
        case "better": Theme.accent
        case "fewer reps", "lower": Theme.yellow
        default: Theme.text2
        }
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(comparison.exercise.name).font(.system(size: 15))
                Text("Best set \(LiftText.set(comparison.today, mode: mode)) vs \(LiftText.set(comparison.last, mode: mode))")
                    .font(.system(size: 12.5)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(comparison.verdict)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(colour)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(colour.opacity(0.16)))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: Done

    private func done() {
        guard let saved = data.finishLift(workout) else { return }
        restEnds = 0
        restLength = 0
        RestAlerts.shared.cancel()
        dismiss()
        guard saveToHealth, let end = saved.endedAt else { return }
        let data = data
        Task {
            do {
                let id = try await LiftHealthWriter.save(name: saved.splitName ?? "Strength", sessionID: saved.id,
                                                         start: saved.startedAt, end: end)
                data.changeLift(saved, "Linking the Apple Health workout") { $0.healthWorkoutID = id }
            } catch {
                data.report("The session is saved in FlowState but not in Apple Health: \(error.localizedDescription)")
            }
        }
    }
}
