import SwiftUI

/// Corrects a finished session (its time, sets and exercises) or logs a past one. Changes stay in
/// this sheet until Save.
struct SessionEditView: View {
    /// A session to open: a finished one, or a new one to fill in.
    struct Subject: Identifiable {
        let workout: LiftWorkout
        let isNew: Bool
        var id: UUID { workout.id }
    }

    private struct SetEdit {
        let exercise: LiftExercise
        /// Nil adds a set.
        let set: LiftSet?
        var sides: Bool { self.set.map { $0.sides != nil } ?? (exercise.perSide == true) }
    }

    static let shortest: TimeInterval = 5 * 60
    static let longest: TimeInterval = 5 * 3_600

    let data: ScreenData
    let lifts: ScreenData.Lifts
    let subject: Subject

    @Environment(\.dismiss) private var dismiss
    @State private var draft: LiftWorkout
    @State private var editing: SetEdit?
    @State private var editLoad = ""
    @State private var editReps = ""
    @State private var editRight = ""
    @State private var adding = false
    @State private var deleting = false
    @State private var problem: String?

    init(data: ScreenData, lifts: ScreenData.Lifts, subject: Subject) {
        self.data = data
        self.lifts = lifts
        self.subject = subject
        _draft = State(initialValue: subject.workout)
    }

    private var changed: Bool { draft != subject.workout }
    private var length: TimeInterval { draft.endedAt?.timeIntervalSince(draft.startedAt) ?? 0 }

    var body: some View {
        NavigationStack {
            List {
                Group {
                    if let problem {
                        Text(problem).font(Theme.font(14)).foregroundStyle(Theme.red)
                    }
                    time
                    ForEach(draft.exercises) { exercise in section(exercise) }
                    Section {
                        Button { adding = true } label: { Label("Add exercise", systemImage: "plus") }
                    }
                    if !subject.isNew {
                        Section {
                            Button("Delete session", role: .destructive) { deleting = true }.foregroundStyle(Theme.red)
                        }
                    }
                }
                .listRowBackground(Theme.surface)
            }
            .flowPage()
            .keepsTyping(draft)
            .navigationTitle(subject.isNew ? "Log a past session" : draft.splitName ?? "Session")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(changed || subject.isNew ? "Cancel" : "Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { SheetButton("Save", disabled: !changed) { save() } }
            }
            .alert(editing.map { $0.set == nil ? "Add a set" : "Correct \($0.exercise.name)" } ?? "", isPresented: Binding(
                get: { editing != nil }, set: { if !$0 { editing = nil } }
            ), presenting: editing) { edit in
                let warmUp = edit.set?.isWarmUp ?? false
                TextField("Load in \(edit.exercise.unit.rawValue)", text: $editLoad).keyboardType(.decimalPad)
                TextField(LiftText.repsUnit(edit.exercise.loadMode).capitalizedFirst, text: $editReps).keyboardType(.numberPad)
                if edit.sides { TextField("Right side", text: $editRight).keyboardType(.numberPad) }
                Button(edit.set == nil ? "Add" : "Save") { apply(edit, warmUp: warmUp) }
                Button(warmUp ? "Save as a counted set" : edit.set == nil ? "Add as a warm-up" : "Save as a warm-up") { apply(edit, warmUp: !warmUp) }
                Button("Cancel", role: .cancel) {}
            } message: { edit in
                Text(LiftText.correctHint(edit.exercise, sides: edit.sides))
            }
            .confirmationDialog("Delete this session?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete session", role: .destructive) {
                    data.deleteLift(draft.id)
                    dismiss()
                }
            } message: {
                Text(LiftText.deleteNote(subject.workout))
            }
            .sheet(isPresented: $adding) {
                AddExerciseView(doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits), finished: lifts.finished,
                                action: "Add") { choice in
                    do {
                        try draft.insertExercise(choice)
                        return true
                    } catch {
                        problem = error.localizedDescription
                        return false
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: Time

    private var time: some View {
        Section {
            DatePicker("Started", selection: Binding(get: { draft.startedAt }, set: { reschedule(start: $0, length: length) }),
                       in: ...Date.now, displayedComponents: [.date, .hourAndMinute])
            Stepper {
                HStack {
                    Text("Length")
                    Spacer(minLength: 8)
                    Text("\(Int((length / 60).rounded())) min").font(Theme.number(15)).foregroundStyle(Theme.text2)
                }
            } onIncrement: {
                reschedule(start: draft.startedAt, length: Self.stepped(length, up: true))
            } onDecrement: {
                reschedule(start: draft.startedAt, length: Self.stepped(length, up: false))
            }
            .accessibilityValue("\(Int((length / 60).rounded())) minutes")
        } header: {
            Text("When")
        } footer: {
            if subject.workout.healthWorkoutID != nil {
                Text("The workout already in Apple Health keeps its own time.").foregroundStyle(Theme.text2)
            }
        }
    }

    /// The next five-minute mark either way, inside the shortest and longest session.
    static func stepped(_ length: TimeInterval, up: Bool) -> TimeInterval {
        let marks = length / 300
        let next = (up ? marks.rounded(.down) + 1 : marks.rounded(.up) - 1) * 300
        return min(max(next, shortest), max(longest, length))
    }

    private func reschedule(start: Date, length: TimeInterval) {
        draft.reschedule(startedAt: start, length: length)
        problem = nil
    }

    // MARK: Exercises

    private func section(_ exercise: LiftExercise) -> some View {
        Section {
            ForEach(exercise.sets) { set in row(set, exercise) }
            Button { open(exercise, set: nil) } label: { Label("Add set", systemImage: "plus") }
        } header: {
            HStack {
                Text(exercise.name)
                Spacer(minLength: 8)
                Menu {
                    Button("Remove exercise", role: .destructive) { draft.dropExercise(exercise.id) }
                } label: {
                    Image(systemName: "ellipsis").frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel("Options for \(exercise.name)")
            }
            .textCase(nil)
        }
    }

    private func row(_ set: LiftSet, _ exercise: LiftExercise) -> some View {
        let number = LiftText.number(set, in: exercise)
        let text = LiftText.set(set, mode: exercise.loadMode)
        let unit = set.load > 0 ? " \(exercise.unit.rawValue)" : ""
        return Button { open(exercise, set: set) } label: {
            HStack {
                Text(set.isWarmUp ? "Warm-up" : "Set \(number)").foregroundStyle(Theme.text2)
                Spacer(minLength: 8)
                Text(text + unit).font(Theme.number(15))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Corrects it")
        .swipeActions {
            Button("Delete", role: .destructive) { draft.dropSet(set.id, from: exercise.id) }.tint(.red)
        }
    }

    /// A new set starts from the one before it, or from the last session of the exercise.
    private func open(_ exercise: LiftExercise, set: LiftSet?) {
        let from = set ?? exercise.sets.last
            ?? LiftProgress.history(of: exercise, in: lifts.finished, excluding: draft.id).first?.best
        editLoad = from.map { LiftText.load($0.load) } ?? ""
        editReps = from.map { "\($0.sides?.left ?? $0.reps)" } ?? ""
        editRight = from.map { "\($0.sides?.right ?? $0.reps)" } ?? ""
        editing = SetEdit(exercise: exercise, set: set)
    }

    private func apply(_ edit: SetEdit, warmUp: Bool) {
        guard let load = LiftText.typedLoad(editLoad, mode: edit.exercise.loadMode), let typed = SideReps.typed(editReps, right: edit.sides ? editRight : nil) else {
            problem = "The set wasn't saved: the weight and \(LiftText.repsUnit(edit.exercise.loadMode)) both need a number."
            Haptics.refused()
            return
        }
        do {
            if let set = edit.set {
                try draft.updateSet(set.id, in: edit.exercise.id, reps: typed.reps, load: load, warmUp: warmUp, sides: typed.sides)
            } else {
                try draft.insertSet(in: edit.exercise.id, reps: typed.reps, load: load, warmUp: warmUp, sides: typed.sides)
            }
            problem = nil
            Haptics.tick()
        } catch {
            problem = error.localizedDescription
            Haptics.refused()
        }
    }

    private func save() {
        do {
            var checked = try draft.checked(now: .now)
            if subject.isNew { checked.spreadSets() }
            guard data.saveSession(checked) else {
                problem = data.error ?? "The session couldn't be saved."
                Haptics.refused()
                return
            }
            Haptics.saved()
            dismiss()
        } catch {
            problem = error.localizedDescription
            Haptics.refused()
        }
    }
}
