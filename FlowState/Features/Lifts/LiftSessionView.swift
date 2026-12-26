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

    enum Field: Hashable { case load(UUID), reps(UUID), right(UUID) }

    struct SetEdit {
        let exercise: LiftExercise
        let set: LiftSet
        var sides: Bool { self.set.sides != nil || exercise.perSide == true }
    }

    struct Problem {
        let exerciseID: UUID
        let text: String
    }

    @Environment(\.tabIsCurrent) var isCurrent

    @AppStorage(RestAlerts.endsKey) var restEnds: Double = 0
    @AppStorage(RestAlerts.lengthKey) var restLength: Int = 0
    /// The timed hold under way: its start (seconds since 1970, 0 for none) and its exercise, so it
    /// survives leaving the session.
    @AppStorage("liftHoldStarted") var holdStarted: Double = 0
    @AppStorage("liftHoldExercise") var holdExercise = ""
    @FocusState var focus: Field?
    @ScaledMetric(relativeTo: .subheadline) var textScale: CGFloat = 1
    @State var loadText: [UUID: String] = [:]
    /// The reps of both sides, or of the left one while sides are logged on their own.
    @State var repsText: [UUID: String] = [:]
    @State var rightText: [UUID: String] = [:]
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
    @State var expandedSets: Set<UUID> = []
    @State var swapping: LiftExercise?
    @State var noting: LiftExercise?
    @State var toast: UndoToast?
    @State var editing: SetEdit?
    @State var editLoad = ""
    @State var editReps = ""
    @State var editRight = ""

    var split: LiftSplit? { workout.plan(lifts.splits.first { $0.id == workout.splitID }) }
    var gear: LiftGear { data.preferences.gear }
    var name: String { workout.splitName ?? "Session" }

    var body: some View {
        let lasts = lastTimes()
        let current = current(lasts)
        ScrollViewReader { proxy in
            session(lasts, current: current)
                .onChange(of: workout.laterIDs) { updateRestTarget(current) }
                .task(id: ScrollTarget(date: workout.lastActivity, exercise: current)) { await showNextSet(proxy, current) }
        }
    }

    private struct ScrollTarget: Equatable {
        let date: Date
        let exercise: UUID?
    }

    func session(_ lasts: [UUID: LiftExercise], current: UUID?) -> some View {
        List {
            Section {
                headerRow(lasts)
            } footer: {
                if Date.now.timeIntervalSince(workout.lastActivity) > LiftWorkout.inactivityLimit {
                    Text("Nothing logged for over an hour. Finish the session if you're done.").foregroundStyle(Theme.text2)
                } else if !workout.exercises.isEmpty {
                    Text("Tap a number to type. Tap the set name for a warm-up. Expand logged sets to correct one.")
                        .foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)
            ForEach(workout.sessionOrder) { exercise in
                exerciseSection(exercise, lasts: lasts, isCurrent: exercise.id == current)
            }
            Section {
                Button { adding = true } label: { Label("Add exercise", systemImage: "plus") }
                Button("Discard session", role: .destructive) { discarding = true }.foregroundStyle(Theme.red)
            }
            .listRowBackground(Theme.surface)
            if let error = data.error {
                Section { Text(error).font(.caption).foregroundStyle(Theme.red) }.listRowBackground(Color.clear)
            }
        }
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBars(lasts) }
        .undoToast($toast)
        .task(id: DemoMode.page == "session-swap" && !lifts.finished.isEmpty) { await showForDemo() }
        .onAppear { keepAwake(isCurrent) }
        .onChange(of: isCurrent) { _, current in keepAwake(current) }
        .onDisappear { keepAwake(false) }
        .task(id: restEnds) { await signalRestEnd() }
        .alert(editing.map { "Correct \($0.exercise.name)" } ?? "", isPresented: Binding(
            get: { editing != nil }, set: { if !$0 { editing = nil } }
        ), presenting: editing) { edit in
            TextField("Load in \(edit.exercise.unit.rawValue)", text: $editLoad).keyboardType(.decimalPad)
            TextField(LiftText.repsUnit(edit.exercise.loadMode).capitalizedFirst, text: $editReps).keyboardType(.numberPad)
            if edit.sides { TextField("Right side", text: $editRight).keyboardType(.numberPad) }
            Button("Save") { correct(edit, warmUp: edit.set.isWarmUp) }
            Button(edit.set.isWarmUp ? "Save as a counted set" : "Save as a warm-up") { correct(edit, warmUp: !edit.set.isWarmUp) }
            Button("Cancel", role: .cancel) {}
        } message: { edit in
            Text(LiftText.correctHint(edit.exercise, sides: edit.sides))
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
        .sheet(item: $noting) { exercise in
            ExerciseNoteView(name: exercise.name, current: lifts.note(exercise.name)) { text in
                data.setNote(text, for: exercise.name)
            }
        }
        .sheet(isPresented: $adding) {
            AddExerciseView(
                doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits),
                finished: lifts.finished,
                action: "Add"
            ) { exercise in
                data.changeLift(workout, "Adding \(exercise.name)") {
                    _ = try $0.addExercise(exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                           equipmentNote: exercise.equipmentNote, muscles: exercise.muscles,
                                           repRange: exercise.repRange, perSide: exercise.perSide)
                }
            }
        }
    }

    // MARK: Header

    private func headerRow(_ lasts: [UUID: LiftExercise]) -> some View {
        let planned = workout.exercises.reduce(0) { $0 + self.planned($1, last: lasts[$1.id]) }
        let done = workout.workingCount
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                TimelineView(.everyMinute) { context in
                    Text("\(LiftText.minutes(from: workout.startedAt, to: context.date)) min so far\(workout.setsEach == nil ? "" : " · short session")")
                        .font(Theme.font(17, weight: .semibold)).lineLimit(1)
                }
                TimelineView(.periodic(from: .now, by: 30)) { tick in
                    let end = workout.estimatedEnd(now: tick.date, restEnd: restEndDate, split: split) {
                        self.planned($0, last: lasts[$0.id])
                    }
                    Text((workout.exercises.isEmpty ? "No exercises yet" : "\(done) of \(LiftText.count(planned, "set", "sets"))") + (end.map { " · ends about " + Format.clock($0) } ?? ""))
                        .font(Theme.font(13)).foregroundStyle(Theme.text2)
                }
                MeterBar(fraction: Double(done) / Double(max(planned, 1)), color: Theme.train, width: 160)
            }
            Spacer(minLength: 0)
            Button("Finish") { finish() }
                .buttonStyle(.bordered)
                .tint(Theme.train)
        }
        .padding(.vertical, 6)
    }

    // MARK: Bottom bars

    /// The rest strip and the typing bar, above the tab bar or the keyboard.
    private func bottomBars(_ lasts: [UUID: LiftExercise]) -> some View {
        VStack(spacing: 8) {
            if restEndDate != nil {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let left = LiftPlan.restLeft(endsAt: restEndDate, now: context.date)
                    let over = left > 0 ? nil : LiftPlan.restOver(endsAt: restEndDate, now: context.date)
                    if left > 0 || over != nil {
                        RestStrip(left: left, over: over, length: restLength, question: question, move: moveRest, skip: endRest)
                    }
                }
            }
            if let typing { typingBar(typing.exercise, typing.part, last: lasts[typing.exercise.id]) }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.vertical, 6)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    /// The newest counted set's question; none for a timed hold, or while a field is open, where it would cover the sets.
    private var question: RestStrip.Question? {
        guard focus == nil, let newest = workout.newestSet, newest.exercise.loadMode != .timed else { return nil }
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
            return (LiftPlan.dropLoad(from: set.load, unit: exercise.unit, mode: exercise.loadMode, gear: gear), set.reps)
        }
        return LiftPlan.suggestion(exercise, last: last, warmUp: isWarmingUp(exercise),
                                   range: LiftPlan.repRange(exercise, in: split), planned: planned(exercise, last: last), gear: gear)
    }

    /// What the field being typed in belongs to.
    private var typing: (exercise: LiftExercise, part: SetPart)? {
        switch focus {
        case .load(let id): session(id).map { (exercise: $0, part: .load) }
        case .reps(let id): session(id).map { (exercise: $0, part: .reps) }
        case .right(let id): session(id).map { (exercise: $0, part: .right) }
        case nil: nil
        }
    }

    func session(_ exerciseID: UUID) -> LiftExercise? {
        workout.exercises.first { $0.id == exerciseID }
    }

    private func typingBar(_ exercise: LiftExercise, _ part: SetPart, last: LiftExercise?) -> some View {
        let isLoad = part == .load
        let suggestion = self.suggestion(exercise, last: last)
        let values = entered(exercise, suggestion: suggestion)
        func step(_ up: Bool) -> String {
            isLoad ? LiftText.load(gear.jump(values.load, up: up, mode: exercise.loadMode, unit: exercise.unit)) : "\(LiftPlan.repStep(exercise.loadMode))"
        }
        let what = isLoad ? exercise.unit.rawValue : exercise.loadMode == .timed ? "seconds" : "rep"
        return VStack(alignment: .leading, spacing: 8) {
            if let load = values.load, let plates = LiftText.plates(load: load, mode: exercise.loadMode, unit: exercise.unit, sizes: gear.sizes(exercise.unit)) {
                Text(plates).font(Theme.font(13)).foregroundStyle(Theme.text2)
            }
            HStack(spacing: 6) {
                BarButton(title: "−\(step(false))") { change(exercise, values, part, up: false) }
                    .accessibilityLabel("\(step(false)) \(what) less")
                BarButton(title: "+\(step(true))") { change(exercise, values, part, up: true) }
                    .accessibilityLabel("\(step(true)) \(what) more")
                nextField(exercise, after: part)
                Button { log(exercise, last: last, suggestion: suggestion) } label: {
                    Text(isWarmingUp(exercise) ? "Log warm-up" : "Log set \(exercise.working.count + 1)").font(Theme.font(15, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
                        .foregroundStyle(Theme.page)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(Theme.train))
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

    /// Moves on to the set's next number: the load, the reps, and the right side's where it has one.
    private func nextField(_ exercise: LiftExercise, after part: SetPart) -> some View {
        let sides = exercise.perSide == true
        return switch part {
        case .load: BarButton(title: sides ? "Left" : exercise.loadMode == .timed ? "Time" : "Reps") { focus = .reps(exercise.id) }
        case .reps where sides: BarButton(title: "Right") { focus = .right(exercise.id) }
        case .reps, .right: BarButton(title: "Load") { focus = .load(exercise.id) }
        }
    }

    /// Both sides' reps as the next set would log them, the right the same as the left until it is
    /// typed; nil when they aren't logged on their own.
    func sides(_ exercise: LiftExercise, left: Int?) -> SideReps? {
        guard exercise.perSide == true, let left else { return nil }
        let right = (rightText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        return SideReps(left: left, right: right.isEmpty ? left : Int(right) ?? 0)
    }

    /// What the next set would log: the typed numbers, else the ones shown in grey.
    func entered(_ exercise: LiftExercise, suggestion: (load: Double, reps: Int)?) -> (load: Double?, reps: Int?) {
        let load = (loadText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        let reps = (repsText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        return (load.isEmpty ? suggestion?.load ?? LiftText.typedLoad(load, mode: exercise.loadMode) : FoodForm.number(load),
                reps.isEmpty ? suggestion?.reps : Int(reps))
    }

    func change(_ exercise: LiftExercise, _ values: (load: Double?, reps: Int?), _ part: SetPart, up: Bool) {
        func stepped(_ reps: Int?) -> String { "\(LiftPlan.stepped(reps: reps ?? 0, up: up, mode: exercise.loadMode))" }
        switch part {
        case .load:
            loadText[exercise.id] = LiftText.load(gear.stepped(values.load ?? 0, up: up, mode: exercise.loadMode, unit: exercise.unit))
        case .reps: repsText[exercise.id] = stepped(values.reps)
        case .right: rightText[exercise.id] = stepped(sides(exercise, left: values.reps)?.right)
        }
        clearProblem(exercise.id)
        Haptics.tick()
    }

    /// Once the rest strip is up, scrolls just enough to show the set to do now.
    private func showNextSet(_ proxy: ScrollViewProxy, _ current: UUID?) async {
        try? await Task.sleep(for: .seconds(0.5))
        guard !Task.isCancelled, focus == nil, isCurrent else { return }
        let returning = current.map { workout.laterIDs?.contains($0) == true } ?? false
        withAnimation { proxy.scrollTo(Self.nextSetID, anchor: returning ? .center : nil) }
    }

    /// A demo launch of the session shows the rest strip, or the open keyboard's bar.
    private func showForDemo() async {
        guard let page = DemoMode.page, let first = workout.exercises.first else { return }
        if page == "session" {
            restLength = 150
            restEnds = Date.now.addingTimeInterval(95).timeIntervalSince1970
        } else if page == "session-swap", !lifts.finished.isEmpty {
            // The full-screen session must finish presenting before it can show a sheet.
            DemoReady.shared.begin()
            defer { DemoReady.shared.end() }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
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
