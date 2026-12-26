import SwiftUI

/// One workout of the split on its own page: its name and exercises, each with its load type,
/// sets and rest. Drag to reorder, swipe left to remove, swipe right to make a superset with the next
/// one, tap one to change it.
struct SplitWorkoutView: View {
    let data: ScreenData
    let splitID: UUID

    @State private var split: LiftSplit?
    @State private var lifts = ScreenData.Lifts.empty
    @State private var name = ""
    @State private var adding = false

    var body: some View {
        List {
            if let split {
                Section("Name") {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)
                        .onSubmit { rename(split) }
                }
                .listRowBackground(Theme.surface)
                Section {
                    ForEach(split.exercises) { exercise in
                        let partner = Superset.partner(of: exercise, in: split.exercises)
                        NavigationLink(value: LiftRoute.exercise(split: split.id, exercise: exercise.id)) {
                            RowView(item: RowItem(exercise.name, sub: LiftText.detail(exercise) + (partner.map { " · superset with \($0.name)" } ?? "")))
                        }
                        .listRowInsets(RowView.listInsets)
                        .swipeActions(edge: .leading) {
                            if let index = split.exercises.firstIndex(where: { $0.id == exercise.id }) {
                                if exercise.pair != nil {
                                    Button("End superset") {
                                        var changed = split
                                        Superset.unpair(&changed.exercises, at: index)
                                        save(changed)
                                    }
                                } else if index + 1 < split.exercises.count {
                                    Button("Superset") {
                                        var changed = split
                                        Superset.pairWithNext(&changed.exercises, at: index)
                                        save(changed)
                                    }
                                    .tint(Theme.sleep)
                                }
                            }
                        }
                    }
                    .onMove { from, to in
                        var changed = split
                        changed.exercises.move(fromOffsets: from, toOffset: to)
                        save(changed)
                    }
                    .onDelete { offsets in
                        var changed = split
                        changed.exercises.remove(atOffsets: offsets)
                        save(changed)
                    }
                    Button { adding = true } label: { Label("Add exercise", systemImage: "plus") }
                } header: {
                    Text("Exercises")
                } footer: {
                    Text(split.exercises.isEmpty ? "Add the exercises you do in this workout." : "About \(LiftPlan.minutes(split)) min. Hold and drag to reorder; swipe left to remove; swipe right to pair one with the next as a superset, done back to back and resting after both. Changes also reach a session already under way.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            } else {
                Text("This workout is no longer in the split.").foregroundStyle(Theme.text2)
            }
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .listGutter()
        .tabPage()
        .navigationTitle(split?.name ?? "Workout")
        .toolbar { EditButton() }
        .task(id: data.revision) {
            lifts = data.lifts()
            split = lifts.splits.first { $0.id == splitID }
            if let split, name.isEmpty { name = split.name }
        }
        .onDisappear {
            if let split { rename(split) }
        }
        .sheet(isPresented: $adding) {
            AddExerciseView(doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits), finished: lifts.finished,
                            action: "Add") { exercise in
                guard let split else { return false }
                var changed = split
                changed.exercises.append(exercise)
                return data.save(changed)
            }
        }
    }

    private func rename(_ split: LiftSplit) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != split.name else { return }
        var changed = split
        changed.name = trimmed
        if !data.save(changed) { name = split.name }
    }

    private func save(_ split: LiftSplit) {
        self.split = split
        data.save(split)
    }
}

/// One exercise of a split workout: what it is and how it is planned. Leaving the page saves it.
struct SplitExerciseView: View {
    let data: ScreenData
    let splitID: UUID
    let exerciseID: UUID

    static let restChoices = [0, 30, 45, 60, 75, 90, 120, 150, 180, 210, 240, 300]

    @Environment(\.dismiss) private var dismiss
    @State private var saved: LiftSplit.Exercise?
    @State private var draft: LiftSplit.Exercise?

    var body: some View {
        Form {
            if let draft = Binding($draft) {
                Section {
                    TextField("Name", text: draft.name).textInputAutocapitalization(.words)
                    Picker("Load", selection: Binding(get: { draft.wrappedValue.loadMode }, set: { mode in
                        draft.wrappedValue.repRange = RepRange.kept(draft.wrappedValue.repRange, from: draft.wrappedValue.loadMode, to: mode)
                        draft.wrappedValue.loadMode = mode
                    })) {
                        ForEach(LoadMode.allCases, id: \.self) { Text(LiftText.mode($0)).tag($0) }
                    }
                    Picker("Unit", selection: draft.unit) {
                        ForEach(LoadUnit.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Setup, such as cable, rope", text: draft.equipmentNote)
                } footer: {
                    Text("\(LiftText.modeHint(draft.wrappedValue.loadMode)). Changing the name, load, setup or unit starts a new history for it.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
                Section {
                    Stepper("\(LiftText.count(draft.wrappedValue.sets, "set", "sets"))", value: Binding(
                        get: { draft.wrappedValue.sets }, set: { draft.wrappedValue.targetSets = $0 }
                    ), in: 1...10)
                    Picker("Rest after each set", selection: Binding(
                        get: { draft.wrappedValue.rest }, set: { draft.wrappedValue.restSeconds = $0 }
                    )) {
                        ForEach(Self.choices(including: draft.wrappedValue.rest), id: \.self) { seconds in
                            Text(seconds == 0 ? "None" : LiftText.rest(seconds)).tag(seconds)
                        }
                    }
                    RepRangePicker(range: draft.repRange, mode: draft.wrappedValue.loadMode)
                    EachSideToggle(isOn: Binding(get: { draft.wrappedValue.perSide == true }, set: { draft.wrappedValue.perSide = $0 }))
                } footer: {
                    Text("The rest counts down after each set and alerts you when it ends. When every set reaches the top, the session says to add weight.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
                Section {
                    MuscleFields(name: draft.wrappedValue.name, muscles: draft.muscles)
                } footer: {
                    Text("Counts its sets per muscle, earlier sessions included. A helper counts as half a set.").foregroundStyle(Theme.text2)
                }
                .listRowBackground(Theme.surface)
            } else {
                Text("This exercise is no longer in the workout.").foregroundStyle(Theme.text2)
            }
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
            }
        }
        .tabPage()
        .navigationTitle(draft?.name ?? "Exercise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                SheetButton("Save", disabled: draft == nil) { if save() { dismiss() } }
            }
        }
        .task {
            saved = data.lifts().splits.first { $0.id == splitID }?.exercises.first { $0.id == exerciseID }
            draft = saved
        }
        .onDisappear { if let draft, !draft.name.isEmpty { save() } }
    }

    static func choices(including value: Int) -> [Int] {
        restChoices.contains(value) ? restChoices : (restChoices + [value]).sorted()
    }

    @discardableResult
    private func save() -> Bool {
        guard let draft, draft != saved else { return draft != nil }
        guard var split = data.lifts().splits.first(where: { $0.id == splitID }),
              let index = split.exercises.firstIndex(where: { $0.id == exerciseID }) else { return false }
        split.exercises[index] = LiftSplit.Exercise(id: draft.id, name: draft.name, loadMode: draft.loadMode, unit: draft.unit,
                                                    equipmentNote: draft.equipmentNote, targetSets: draft.targetSets,
                                                    restSeconds: draft.restSeconds, repRange: draft.repRange,
                                                    muscles: draft.muscles, pair: draft.pair, perSide: draft.perSide)
        guard data.save(split) else { return false }
        saved = draft
        return true
    }
}
