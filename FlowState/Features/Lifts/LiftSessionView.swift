import SwiftUI
import UIKit

/// The session in progress, as accepted: a header with its time, set count and Finish; then each
/// exercise's set table. The set to do now opens as a block (`NextSetBlock`) showing the set before it
/// (or last time's); the other exercises' next sets stay a row with ✓. While a number is open, a bar
/// above the keyboard steps it, names the plates and logs the set. The rest counts down in a strip at
/// the bottom, asking how many more reps the set had in it (`RestStrip`). Tapping the next set's
/// number makes it a warm-up, marked W; tapping a logged set corrects it. The page scrolls to the set
/// to do now, and the screen stays on while the session is in view. Before its first set an exercise
/// can be swapped for today only (`SwapExerciseView`), and its own note shows under its name. Log and
/// drop opens a lighter drop set with no rest; two exercises paired as a superset alternate with no
/// rest between them, resting after both.
struct LiftSessionView: View {
    let data: ScreenData
    let workout: LiftWorkout
    let lifts: ScreenData.Lifts
    let onFinish: (LiftWorkout) -> Void

    /// The open block's place in the list.
    static let nextSetID = "next-set"

    enum Field: Hashable { case load(UUID), reps(UUID) }

    struct SetEdit {
        let exercise: LiftExercise
        let set: LiftSet
    }

    struct Problem {
        let exerciseID: UUID
        let text: String
    }

    @Environment(\.tabIsCurrent) var isCurrent

    @AppStorage(RestAlerts.endsKey) var restEnds: Double = 0
    @AppStorage(RestAlerts.lengthKey) var restLength: Int = 0
    @FocusState var focus: Field?
    @ScaledMetric(relativeTo: .subheadline) var textScale: CGFloat = 1
    @State var loadText: [UUID: String] = [:]
    @State var repsText: [UUID: String] = [:]
    @State var extraSets: [UUID: Int] = [:]
    /// Exercises whose next set is a warm-up.
    @State var warmingUp: Set<UUID> = []
    /// The exercise whose drop set is open, after Log and drop.
    @State var dropping: UUID?
    @State private var adding = false
    @State var removing: LiftExercise?
    @State private var discarding = false
    @State var endingEmpty = false
    @State var problem: Problem?
    @State var history: LiftExercise?
    @State var swapping: LiftExercise?
    @State var noting: LiftExercise?
    /// Writing the split workout's own note.
    @State var notingWorkout = false
    @State var toast: UndoToast?
    @State var editing: SetEdit?
    @State var editLoad = ""
    @State var editReps = ""

    var split: LiftSplit? { workout.plan(lifts.splits.first { $0.id == workout.splitID }) }
    var name: String { workout.splitName ?? "Session" }

    var body: some View {
        let lasts = lastTimes()
        let current = current(lasts)
        ScrollViewReader { proxy in
            session(lasts, current: current)
                .task(id: workout.lastActivity) { await showNextSet(proxy) }
        }
    }

    func session(_ lasts: [UUID: LiftExercise], current: UUID?) -> some View {
        List {
            Section {
                headerRow(lasts)
                workoutNoteRow
            } footer: {
                if Date.now.timeIntervalSince(workout.lastActivity) > LiftWorkout.inactivityLimit {
                    Text("Nothing logged for over an hour. Finish the session if you're done.").foregroundStyle(Theme.text2)
                } else {
                    Text("Tap Log set or ✓ as shown. − and + change it; tap a number to type. Tap the set's own name for a warm-up, and a logged set to correct it.")
                        .foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)
            ForEach(workout.exercises) { exercise in
                exerciseSection(exercise, last: lasts[exercise.id], isCurrent: exercise.id == current)
            }
            Section {
                Button { adding = true } label: { Label("Add exercise", systemImage: "plus") }
                Button("Discard session", role: .destructive) { discarding = true }
            }
            .listRowBackground(Theme.surface)
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBars(lasts) }
        .undoToast($toast)
        .task { await showForDemo() }
        .onAppear { keepAwake(isCurrent) }
        .onChange(of: isCurrent) { _, current in keepAwake(current) }
        .onDisappear { keepAwake(false) }
        .task(id: restEnds) { await signalRestEnd() }
        .alert(editing.map { "Correct \($0.exercise.name)" } ?? "", isPresented: Binding(
            get: { editing != nil }, set: { if !$0 { editing = nil } }
        ), presenting: editing) { edit in
            TextField("Load in \(edit.exercise.unit.rawValue)", text: $editLoad).keyboardType(.decimalPad)
            TextField("Reps", text: $editReps).keyboardType(.numberPad)
            Button("Save") { correct(edit, warmUp: edit.set.isWarmUp) }
            Button(edit.set.isWarmUp ? "Save as a counted set" : "Save as a warm-up") { correct(edit, warmUp: !edit.set.isWarmUp) }
            Button("Cancel", role: .cancel) {}
        } message: { edit in
            Text("Load in \(edit.exercise.unit.rawValue), then reps.")
        }
        .confirmationDialog(removing.map { "Remove \($0.name) from this session?" } ?? "", isPresented: Binding(
            get: { removing != nil }, set: { if !$0 { removing = nil } }
        ), titleVisibility: .visible, presenting: removing) { exercise in
            Button("Remove with its sets", role: .destructive) { remove(exercise) }
        } message: { _ in
            Text("Its logged sets are deleted. The split keeps the exercise for next time.")
        }
        .confirmationDialog("Discard this session?", isPresented: $discarding, titleVisibility: .visible) {
            Button("Discard session", role: .destructive) {
                data.deleteLift(workout.id)
                endRest()
            }
        } message: {
            Text("Every set logged in it is deleted.")
        }
        .confirmationDialog("Nothing logged yet", isPresented: $endingEmpty, titleVisibility: .visible) {
            Button("End without saving", role: .destructive) {
                _ = data.finishLift(workout)
                endRest()
            }
        } message: {
            Text("A session with no sets isn't kept.")
        }
        .sheet(item: $history) { exercise in
            LiftHistoryView(exercise: exercise, sessions: LiftProgress.history(of: exercise, in: lifts.finished))
        }
        .sheet(item: $swapping) { exercise in
            SwapExerciseView(
                exercise: exercise,
                choices: LiftSwap.choices(for: exercise, in: workout, splits: lifts.splits, finished: lifts.finished),
                doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits),
                finished: lifts.finished
            ) { choice in swap(exercise, for: choice) }
        }
        .sheet(isPresented: $notingWorkout) {
            ExerciseNoteView(name: name, current: splitWorkout?.note, placeholder: "Which rack, what to stretch first",
                             footer: "Shows at the top of every \(name) session and on Train before it starts.") { text in
                saveWorkoutNote(text)
            }
        }
        .sheet(item: $noting) { exercise in
            ExerciseNoteView(name: exercise.name, current: lifts.note(exercise.name)) { text in
                data.setNote(text, for: exercise.name)
            }
        }
        .sheet(isPresented: $adding) {
            AddExerciseView(
                doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits),
                finished: lifts.finished,
                action: "Add",
                fewest: lifts.fewestPicks(weekday: data.preferences.weekday, excluding: workout.exercises.map(\.name))
            ) { exercise in
                data.changeLift(workout, "Adding \(exercise.name)") {
                    _ = try $0.addExercise(exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                           equipmentNote: exercise.equipmentNote, muscles: exercise.muscles,
                                           repRange: exercise.repRange)
                }
            }
        }
    }

    // MARK: Header

    private func headerRow(_ lasts: [UUID: LiftExercise]) -> some View {
        let planned = workout.exercises.reduce(0) { $0 + self.planned($1, last: lasts[$1.id]) }
        let done = workout.setCount
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                TimelineView(.everyMinute) { context in
                    Text("\(LiftText.minutes(from: workout.startedAt, to: context.date)) min so far\(workout.setsEach == nil ? "" : " · short session")")
                        .font(Theme.font(17, weight: .semibold)).lineLimit(1)
                }
                Text("\(done) of \(planned) sets").font(Theme.font(13)).foregroundStyle(Theme.text2)
                MeterBar(fraction: Double(done) / Double(max(planned, 1)), color: Theme.accent, width: 160)
            }
            Spacer(minLength: 0)
            Button("Finish") { finish() }
                .buttonStyle(.bordered)
                .tint(Theme.accent)
        }
        .padding(.vertical, 6)
    }

    /// The split workout as saved, note included; nil for an empty session.
    private var splitWorkout: LiftSplit? { lifts.splits.first { $0.id == workout.splitID } }

    /// The split workout's note under the header, or a grey Add a note; none in an empty session.
    @ViewBuilder
    private var workoutNoteRow: some View {
        if let split = splitWorkout {
            Button { notingWorkout = true } label: {
                Text(split.note ?? "Add a note for \(split.name)")
                    .font(Theme.font(14))
                    .foregroundStyle(split.note == nil ? Theme.text2 : Theme.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .accessibilityHint(split.note == nil ? "Writes a note for this workout" : "Changes this workout's note")
        }
    }

    private func saveWorkoutNote(_ text: String) -> Bool {
        guard var split = splitWorkout else { return false }
        split.setNote(text)
        return data.save(split)
    }

    // MARK: Bottom bars

    /// The rest strip and the typing bar, above the tab bar or the keyboard.
    private func bottomBars(_ lasts: [UUID: LiftExercise]) -> some View {
        VStack(spacing: 8) {
            if restEndDate != nil {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = LiftPlan.restLeft(endsAt: restEndDate, now: context.date)
                    if left > 0 {
                        RestStrip(left: left, length: restLength, question: question, move: moveRest, skip: endRest)
                    }
                }
            }
            if let typing { typingBar(typing.exercise, isLoad: typing.isLoad, last: lasts[typing.exercise.id]) }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 6)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The newest counted set's question; none while a field is open, where it would cover the sets.
    private var question: RestStrip.Question? {
        guard focus == nil, let newest = workout.newestSet else { return nil }
        return RestStrip.Question(number: newest.number, answer: newest.set.repsLeft) { answer in
            let saved = data.changeLift(workout, "Saving the reps left") {
                try $0.setRepsLeft(answer, of: newest.set.id, in: newest.exercise.id)
            }
            if saved { Haptics.tick() } else { Haptics.refused() }
        }
    }

    func isWarmingUp(_ exercise: LiftExercise) -> Bool { warmingUp.contains(exercise.id) }

    func suggestion(_ exercise: LiftExercise, last: LiftExercise?) -> (load: Double, reps: Int)? {
        if dropping == exercise.id, let set = exercise.counted.last {
            return (LiftPlan.dropLoad(from: set.load, unit: exercise.unit), set.reps)
        }
        return LiftPlan.suggestion(exercise, last: last, warmUp: isWarmingUp(exercise),
                                   range: LiftPlan.repRange(exercise, in: split), planned: planned(exercise, last: last))
    }

    /// What the field being typed in belongs to.
    private var typing: (exercise: LiftExercise, isLoad: Bool)? {
        switch focus {
        case .load(let id): session(id).map { (exercise: $0, isLoad: true) }
        case .reps(let id): session(id).map { (exercise: $0, isLoad: false) }
        case nil: nil
        }
    }

    func session(_ exerciseID: UUID) -> LiftExercise? {
        workout.exercises.first { $0.id == exerciseID }
    }

    private func typingBar(_ exercise: LiftExercise, isLoad: Bool, last: LiftExercise?) -> some View {
        let suggestion = self.suggestion(exercise, last: last)
        let values = entered(exercise, suggestion: suggestion)
        let step = isLoad ? LiftText.load(LiftPlan.loadStep(exercise.unit)) : "1"
        let what = isLoad ? exercise.unit.rawValue : "rep"
        return VStack(alignment: .leading, spacing: 8) {
            if let load = values.load, let plates = LiftText.plates(load: load, mode: exercise.loadMode, unit: exercise.unit) {
                Text(plates).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            HStack(spacing: 6) {
                BarButton(title: "−\(step)") { change(exercise, values, isLoad: isLoad, up: false) }
                    .accessibilityLabel("\(step) \(what) less")
                BarButton(title: "+\(step)") { change(exercise, values, isLoad: isLoad, up: true) }
                    .accessibilityLabel("\(step) \(what) more")
                BarButton(title: isLoad ? "Reps" : "Load") { focus = isLoad ? .reps(exercise.id) : .load(exercise.id) }
                Button { log(exercise, last: last, suggestion: suggestion) } label: {
                    Text(isWarmingUp(exercise) ? "Log warm-up" : "Log set \(exercise.working.count + 1)").font(Theme.font(15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(Theme.page)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(Theme.accent))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                Button { focus = nil } label: {
                    Image(systemName: "keyboard.chevron.compact.down").font(Theme.font(17)).foregroundStyle(Theme.text2)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Hide the keyboard")
            }
        }
        .padding(10)
        .background(PanelSurface())
    }

    /// What the next set would log: the typed numbers, else the ones shown in grey.
    func entered(_ exercise: LiftExercise, suggestion: (load: Double, reps: Int)?) -> (load: Double?, reps: Int?) {
        let load = (loadText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        let reps = (repsText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        return (load.isEmpty ? suggestion?.load : FoodForm.number(load), reps.isEmpty ? suggestion?.reps : Int(reps))
    }

    func change(_ exercise: LiftExercise, _ values: (load: Double?, reps: Int?), isLoad: Bool, up: Bool) {
        if isLoad {
            loadText[exercise.id] = LiftText.load(LiftPlan.stepped(load: values.load ?? 0, unit: exercise.unit, up: up))
        } else {
            repsText[exercise.id] = "\(LiftPlan.stepped(reps: values.reps ?? 0, up: up))"
        }
        Haptics.tick()
    }

    /// Once the rest strip is up, scrolls just enough to show the set to do now.
    private func showNextSet(_ proxy: ScrollViewProxy) async {
        try? await Task.sleep(for: .seconds(0.5))
        guard !Task.isCancelled, focus == nil, isCurrent else { return }
        withAnimation { proxy.scrollTo(Self.nextSetID) }
    }

    /// A demo launch of the session shows the rest strip, or the open keyboard's bar.
    private func showForDemo() async {
        guard let page = DemoMode.page, let first = workout.exercises.first else { return }
        if page == "session" {
            restLength = 150
            restEnds = Date.now.addingTimeInterval(95).timeIntervalSince1970
        } else if page == "session-swap" {
            restEnds = 0
            swapping = workout.exercises.first { exercise in
                exercise.sets.isEmpty && !LiftSwap.choices(for: exercise, in: workout, splits: lifts.splits, finished: lifts.finished).isEmpty
            }
        } else if page == "session-typing" {
            restEnds = 0
            try? await Task.sleep(for: .seconds(1))
            focus = .load(first.id)
        }
    }
}
