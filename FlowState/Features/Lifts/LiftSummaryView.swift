import SwiftUI

/// The finish summary before Done: the session's size and calories, its heart, its records, each
/// exercise against last time, how it differed from its split workout (kept there on a tap, with
/// Undo), a picture to share, and the switch that saves it to Apple Health as a strength workout
/// (off by default, remembered).
struct LiftSummaryView: View {
    static let saveToHealthKey = "liftsSaveToHealth"

    let data: ScreenData
    let workout: LiftWorkout
    let finished: [LiftWorkout]
    let profile: Profile
    let history: [DailyInputs]

    @Environment(\.dismiss) private var dismiss
    @AppStorage(LiftSummaryView.saveToHealthKey) private var saveToHealth = false
    @AppStorage(RestAlerts.endsKey) private var restEnds: Double = 0
    @AppStorage(RestAlerts.lengthKey) private var restLength: Int = 0
    @State private var openedAt = Date.now
    @State private var energy: LiftEnergy?
    /// The session's heart rate from the Watch, read when the summary opens.
    @State private var heart: SessionHeart?
    /// The split workout as saved, and the session as stored, reloaded after a change is kept.
    @State private var split: LiftSplit?
    @State private var stored: LiftWorkout?
    /// The changes whose switch is on.
    @State private var kept: Set<String> = []
    @State private var toast: UndoToast?

    var body: some View {
        let preview = LiftPlan.preview(workout, at: openedAt)
        let minutes = LiftText.minutes(from: preview.startedAt, to: preview.endedAt ?? openedAt)
        let records = LiftProgress.records(in: preview, earlier: finished)
        NavigationStack {
            List {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(workout.splitName ?? "Session").font(Theme.font(22, weight: .bold))
                            Text("\(minutes) min · \(LiftText.count(preview.setCount, "set", "sets")) · \(LiftText.count(preview.exercises.count, "exercise", "exercises"))")
                                .font(Theme.font(14)).foregroundStyle(Theme.text2)
                        }
                        .padding(.vertical, 4)
                    }
                    if let energy {
                        let calories = LiftText.calories(energy, units: data.preferences.units)
                        Section {
                            RowView(item: RowItem("Calories", sub: calories.sub, value: calories.value, unit: data.preferences.units.energyName))
                            if let apple = appleEnergy(preview) {
                                RowView(item: RowItem("Apple says", sub: "From the Watch's strength workout; shown beside, not added",
                                                      value: data.preferences.units.energyText(apple), color: Theme.text2))
                            }
                        } footer: {
                            Text("A range, because no method measures lifting calories well; the middle counts in your day.")
                                .foregroundStyle(Theme.text2)
                        }
                    }
                    if let heart { heartSection(heart) }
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
                    if let split {
                        let changes = SplitChanges.compute(LiftPlan.preview(stored ?? workout, at: openedAt), split: split)
                        if !changes.isEmpty {
                            SplitChangesSection(split: split, changes: changes, kept: $kept) { keep($0, in: split) }
                        }
                    }
                    Section {
                        Toggle(isOn: $saveToHealth) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text("Save to Apple Health")
                                Text("As a strength workout, \(minutes) min").font(Theme.font(12.5)).foregroundStyle(Theme.text2)
                            }
                        }
                        .tint(Theme.accent)
                    } footer: {
                        Text("Off by default and remembered for next time. Only the start and end are saved; Apple's own readings stay the source for energy and heart rate.").foregroundStyle(Theme.text2)
                    }
                    Section {
                        Button { done() } label: {
                            Text("Done").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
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
                .listRowBackground(Theme.surface)
            }
            .listStyle(.insetGrouped)
            .flowPage()
            .undoToast($toast)
            .overlay {
                // Demo screenshots only: the shared image over the summary.
                if DemoMode.page == "lift-share" {
                    ScrollView { ShareCardView(card: LiftShare.card(preview, minutes: minutes, records: records.count)).frame(maxWidth: .infinity) }
                        .background(Theme.page)
                }
            }
            .task {
                reloadSplit()
                if let split {
                    kept = Set(SplitChanges.compute(preview, split: split).filter(\.keptByDefault).map(\.id))
                }
                energy = data.liftEnergy(preview, profile: profile, history: history)
                heart = await readHeart(DateInterval(start: preview.startedAt, end: max(preview.startedAt, preview.endedAt ?? openedAt)))
            }
            .navigationTitle("Finished")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Keep going") { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    ShareCardButton(card: LiftShare.card(preview, minutes: minutes, records: records.count))
                }
            }
        }
    }

    // MARK: Rows

    private func readHeart(_ interval: DateInterval) async -> SessionHeart? {
        let samples: [HeartRateSample]
        if DemoMode.isOn {
            samples = DemoData.liftHeart(interval)
        } else {
            do {
                samples = try await HeartRateReader.read(interval)
            } catch {
                data.report("The session's heart rate couldn't be read: \(error.localizedDescription)")
                return nil
            }
        }
        return SessionHeart.make(samples, interval: interval, history: ScoreHistory(history), profile: profile)
    }

    /// Strain, average and highest heart rate, and time in each zone, from the Watch.
    private func heartSection(_ heart: SessionHeart) -> some View {
        Section {
            if let strain = heart.strain {
                RowView(item: RowItem("Strain", sub: "From the Watch's heart rate in the session", value: Format.number(strain, digits: 1), unit: "of 21"))
            }
            RowView(item: RowItem("Heart rate", sub: "Average · highest", value: Format.number(heart.average),
                                  unit: "· \(Format.number(heart.highest)) bpm"))
            if heart.zoneSeconds.reduce(0, +) > 0 {
                ZoneStack(seconds: heart.zoneSeconds)
            }
        } header: {
            Text("Your heart")
        } footer: {
            Text("Lifting raises heart rate in short bursts, so strain stays modest even on a hard day; it isn't a measure of the work your muscles did.")
                .foregroundStyle(Theme.text2)
        }
    }

    /// Active calories Apple counted for a strength workout over most of the session.
    private func appleEnergy(_ preview: LiftWorkout) -> Double? {
        guard let end = preview.endedAt else { return nil }
        let day = Day(preview.startedAt)
        return history.first { $0.day == day }?.workouts.first { workout in
            let overlap = min(end, workout.end).timeIntervalSince(max(preview.startedAt, workout.start))
            return TodayDone.strength.contains(workout.activity) && overlap >= end.timeIntervalSince(preview.startedAt) / 2
        }?.activeEnergy
    }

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
                  let today = LiftProgress.bestSet(exercise.working) else { return nil }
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
                Text(comparison.exercise.name).font(Theme.font(15))
                Text("Best set \(LiftText.set(comparison.today, mode: mode)) vs \(LiftText.set(comparison.last, mode: mode))")
                    .font(Theme.font(12.5)).foregroundStyle(Theme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(comparison.verdict)
                .font(Theme.font(12, weight: .semibold))
                .foregroundStyle(colour)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(colour.opacity(0.16)))
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    // MARK: The split

    private func reloadSplit() {
        let lifts = data.lifts()
        split = lifts.splits.first { $0.id == workout.splitID }
        stored = lifts.active.flatMap { $0.id == workout.id ? $0 : nil }
    }

    /// Keeps the chosen changes in the split workout, with Undo putting it back as it was.
    private func keep(_ chosen: [SplitChanges.Change], in split: LiftSplit) {
        guard !chosen.isEmpty, data.save(SplitChanges.apply(chosen, to: split)) else { return }
        reloadSplit()
        toast = UndoToast(text: "\(LiftText.count(chosen.count, "change", "changes")) kept in \(split.name)") {
            guard data.save(split) else { return false }
            reloadSplit()
            return true
        }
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
