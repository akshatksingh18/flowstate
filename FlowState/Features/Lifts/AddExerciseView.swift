import SwiftUI

/// Adding an exercise to a session or a workout of the split: search what was done before (it
/// keeps its load type and setup, so history carries on), or one short form for a new one.
struct AddExerciseView: View {
    let doneBefore: [LiftSplit.Exercise]
    let finished: [LiftWorkout]
    /// The confirm button's title.
    let action: String
    var title = "Add exercise"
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
    /// Nil follows the name.
    @State private var perSide: Bool?
    @State private var primed = false

    var body: some View {
        NavigationStack {
            List {
                Group {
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
                        RepRangePicker(range: $range, mode: mode)
                        EachSideToggle(isOn: Binding(get: { perSide ?? SideReps.guess(name) }, set: { perSide = $0 }))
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
            .keepsTyping([name, setup])
            .searchable(text: $query, prompt: "Search exercises")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    SheetButton(action, disabled: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        add(LiftSplit.Exercise(name: name, loadMode: mode, unit: unit, equipmentNote: setup,
                                               repRange: range, muscles: muscles,
                                               perSide: perSide ?? (SideReps.guess(name) ? true : nil)))
                    }
                }
            }
            .onChange(of: query) { old, text in
                // The search doubles as the new exercise's name until the name is typed in.
                if name.isEmpty || !primed { name = Self.name(name, search: text, before: old) }
            }
            .onChange(of: mode) { old, new in range = RepRange.kept(range, from: old, to: new) }
            .onChange(of: name) { _, text in primed = text != query }
            .onAppear {
                if let recent = doneBefore.first { unit = recent.unit }
            }
        }
        .preferredColorScheme(.dark)
    }

    /// The new exercise's name after the search changes. Closing or clearing the search keeps it, since
    /// Add only shows once the search is closed; deleting its last letter empties it.
    static func name(_ name: String, search: String, before old: String) -> String {
        search.isEmpty && old.count > 1 ? name : search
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
            parts.append("last \(LiftText.setWithUnit(best, mode: exercise.loadMode, unit: exercise.unit))")
        }
        return parts.joined(separator: " · ")
    }

    private func add(_ exercise: LiftSplit.Exercise) {
        let fresh = LiftSplit.Exercise(name: exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                       equipmentNote: exercise.equipmentNote, repRange: exercise.repRange,
                                       muscles: exercise.muscles, perSide: exercise.perSide)
        if onAdd(fresh) { dismiss() }
    }
}
