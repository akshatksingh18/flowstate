import SwiftUI

/// Adding an exercise to a session or a workout of the split: exercises for the muscles trained
/// least over 12 weeks first, then search what was done before (it keeps its load type and setup,
/// so history carries on), or one short form for a new one.
struct AddExerciseView: View {
    let doneBefore: [LiftSplit.Exercise]
    let finished: [LiftWorkout]
    /// The confirm button's title.
    let action: String
    var title = "Add exercise"
    /// Offered at the top before a search; none when swapping.
    var fewest: FewestPicks?
    /// Adds it; true closes the sheet.
    let onAdd: (LiftSplit.Exercise) -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var name = ""
    @State private var mode: LoadMode = .platesPerSide
    @State private var unit: LoadUnit = .kg
    @State private var setup = ""
    @State private var range: RepRange? = .usual
    @State private var muscles: MuscleWork?
    @State private var primed = false

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if let fewest, query.isEmpty {
                        Section {
                            ForEach(fewest.picks) { pick in
                                Button { add(pick.exercise) } label: {
                                    RowView(item: RowItem(pick.exercise.name,
                                                          sub: "\(LiftText.list(pick.muscles.map(\.rawValue))) · \(detail(pick.exercise))"))
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(RowView.listInsets)
                            }
                        } header: {
                            HStack {
                                Text("For your fewest")
                                Spacer(minLength: 8)
                                Text(LiftText.list(fewest.muscles.map(\.rawValue))).font(.caption)
                            }
                        } footer: {
                            Text("Done before, working one of the two muscles with the fewest sets a week over 12 weeks. Not a target: the quickest way to add one.")
                                .foregroundStyle(Theme.text2)
                        }
                    }
                    let matches = self.matches
                    if !matches.isEmpty {
                        Section {
                            ForEach(matches) { exercise in
                                Button { add(exercise) } label: {
                                    RowView(item: RowItem(exercise.name, sub: detail(exercise)))
                                }
                                .buttonStyle(.plain)
                                .listRowInsets(RowView.listInsets)
                            }
                        } header: {
                            Text("Done before")
                        } footer: {
                            Text("Pick one to continue its history and records.").foregroundStyle(Theme.text2)
                        }
                    }
                    Section {
                        TextField("Name", text: $name)
                            .textInputAutocapitalization(.words)
                        Picker("Load", selection: $mode) {
                            ForEach(LoadMode.allCases, id: \.self) { mode in
                                Text(LiftText.mode(mode)).tag(mode)
                            }
                        }
                        Picker("Unit", selection: $unit) {
                            ForEach(LoadUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        TextField("Setup, such as cable, rope", text: $setup)
                        RepRangePicker(range: $range)
                        MuscleFields(name: name, muscles: $muscles)
                    } header: {
                        Text("New exercise")
                    } footer: {
                        Text("\(LiftText.modeHint(mode)). A different name, load or setup counts as a different exercise.").foregroundStyle(Theme.text2)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .flowPage()
            .searchable(text: $query, prompt: "Search exercises")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action) {
                        add(LiftSplit.Exercise(name: name, loadMode: mode, unit: unit, equipmentNote: setup,
                                               repRange: range, muscles: muscles))
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onChange(of: query) { _, text in
                // The search doubles as the new exercise's name until the name is typed in.
                if name.isEmpty || !primed { name = text }
            }
            .onChange(of: name) { _, text in primed = text != query }
            .onAppear {
                if let recent = doneBefore.first { unit = recent.unit }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var matches: [LiftSplit.Exercise] {
        let key = LiftName.key(query)
        guard !key.isEmpty else { return Array(doneBefore.prefix(12)) }
        return doneBefore.filter { LiftName.key($0.name).contains(key) }
    }

    /// "Per hand · cable · last 10 × 12 kg".
    private func detail(_ exercise: LiftSplit.Exercise) -> String {
        var parts = [LiftText.mode(exercise.loadMode)]
        if !exercise.equipmentNote.isEmpty { parts.append(exercise.equipmentNote) }
        let probe = LiftExercise(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit, equipmentNote: exercise.equipmentNote)
        if let best = LiftProgress.history(of: probe, in: finished).first?.best {
            parts.append("last \(LiftText.set(best, mode: exercise.loadMode)) \(exercise.unit.rawValue)")
        }
        return parts.joined(separator: " · ")
    }

    private func add(_ exercise: LiftSplit.Exercise) {
        let fresh = LiftSplit.Exercise(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                       equipmentNote: exercise.equipmentNote, repRange: exercise.repRange,
                                       muscles: exercise.muscles)
        if onAdd(fresh) { dismiss() }
    }
}

extension ScreenData.Lifts {
    /// What Add exercise offers first, from the log as it stands, leaving out `excluding`.
    func fewestPicks(weekday: Int, excluding: [String], now: Date = .now) -> FewestPicks? {
        let book = MuscleBook(splits: splits, finished: finished)
        let span = MuscleSpan.compute(finished, book: book, now: now, weekday: weekday, calendar: .current)
        return FewestPicks.compute(span: span, doneBefore: LiftPlan.doneBefore(finished, splits: splits), book: book,
                                   excluding: excluding)
    }
}
