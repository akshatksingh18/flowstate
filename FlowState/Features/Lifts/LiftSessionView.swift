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
    private static let nextSetID = "next-set"

    private enum Field: Hashable { case load(UUID), reps(UUID) }

    private struct SetEdit {
        let exercise: LiftExercise
        let set: LiftSet
    }

    private struct Problem {
        let exerciseID: UUID
        let text: String
    }

    @Environment(\.tabIsCurrent) private var isCurrent

    @AppStorage(RestAlerts.endsKey) private var restEnds: Double = 0
    @AppStorage(RestAlerts.lengthKey) private var restLength: Int = 0
    @FocusState private var focus: Field?
    @ScaledMetric(relativeTo: .subheadline) private var textScale: CGFloat = 1
    @State private var loadText: [UUID: String] = [:]
    @State private var repsText: [UUID: String] = [:]
    @State private var extraSets: [UUID: Int] = [:]
    /// Exercises whose next set is a warm-up.
    @State private var warmingUp: Set<UUID> = []
    /// The exercise whose drop set is open, after Log and drop.
    @State private var dropping: UUID?
    @State private var adding = false
    @State private var removing: LiftExercise?
    @State private var discarding = false
    @State private var endingEmpty = false
    @State private var problem: Problem?
    @State private var history: LiftExercise?
    @State private var swapping: LiftExercise?
    @State private var noting: LiftExercise?
    @State private var toast: UndoToast?
    @State private var editing: SetEdit?
    @State private var editLoad = ""
    @State private var editReps = ""

    private var split: LiftSplit? { workout.plan(lifts.splits.first { $0.id == workout.splitID }) }
    private var name: String { workout.splitName ?? "Session" }

    var body: some View {
        let lasts = lastTimes()
        let current = current(lasts)
        ScrollViewReader { proxy in
            session(lasts, current: current)
                .task(id: workout.lastActivity) { await showNextSet(proxy) }
        }
    }

    private func session(_ lasts: [UUID: LiftExercise], current: UUID?) -> some View {
        List {
            Section {
                headerRow(lasts)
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

    private func isWarmingUp(_ exercise: LiftExercise) -> Bool { warmingUp.contains(exercise.id) }

    private func suggestion(_ exercise: LiftExercise, last: LiftExercise?) -> (load: Double, reps: Int)? {
        if dropping == exercise.id, let set = exercise.counted.last {
            return (LiftPlan.dropLoad(from: set.load, unit: exercise.unit), set.reps)
        }
        return LiftPlan.suggestion(exercise, last: last, warmUp: isWarmingUp(exercise))
    }

    /// What the field being typed in belongs to.
    private var typing: (exercise: LiftExercise, isLoad: Bool)? {
        switch focus {
        case .load(let id): session(id).map { (exercise: $0, isLoad: true) }
        case .reps(let id): session(id).map { (exercise: $0, isLoad: false) }
        case nil: nil
        }
    }

    private func session(_ exerciseID: UUID) -> LiftExercise? {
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
    private func entered(_ exercise: LiftExercise, suggestion: (load: Double, reps: Int)?) -> (load: Double?, reps: Int?) {
        let load = (loadText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        let reps = (repsText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        return (load.isEmpty ? suggestion?.load : FoodForm.number(load), reps.isEmpty ? suggestion?.reps : Int(reps))
    }

    private func change(_ exercise: LiftExercise, _ values: (load: Double?, reps: Int?), isLoad: Bool, up: Bool) {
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

    // MARK: Exercises

    private func exerciseSection(_ exercise: LiftExercise, last: LiftExercise?, isCurrent: Bool) -> some View {
        let planned = self.planned(exercise, last: last)
        let suggestion = self.suggestion(exercise, last: last)
        return Section {
            columns(unit: exercise.unit)
                .listRowBackground(Theme.surface)
            ForEach(exercise.sets) { set in
                doneRow(set, exercise: exercise, last: last)
                    .listRowBackground(Theme.surface)
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            data.changeLift(workout, "Deleting the set") { try $0.removeSet(set.id, from: exercise.id) }
                        }
                    }
            }
            if exercise.working.count < planned || dropping == exercise.id {
                if isCurrent {
                    nextBlock(exercise, last: last, suggestion: suggestion)
                } else {
                    nextRow(exercise, last: last, suggestion: suggestion)
                }
            }
            if let problem, problem.exerciseID == exercise.id {
                Text(problem.text).font(.caption).foregroundStyle(Theme.red).listRowBackground(Theme.surface)
            }
            if exercise.working.count + 1 < planned {
                ForEach(exercise.working.count + 1 ..< planned, id: \.self) { index in
                    laterRow(index: index, last: last, mode: exercise.loadMode)
                        .listRowBackground(Theme.surface)
                }
            }
            Button {
                extraSets[exercise.id, default: 0] += 1
            } label: {
                Label("Add set", systemImage: "plus").font(Theme.font(14))
            }
            .buttonStyle(.borderless)
            .listRowBackground(Theme.surface)
        } header: {
            header(exercise)
        } footer: {
            Text(footer(exercise, last: last)).foregroundStyle(Theme.text2)
        }
    }

    /// The name with its load type, swap and menu; then what it stands in for today, and its note.
    private func header(_ exercise: LiftExercise) -> some View {
        let note = lifts.note(exercise.name)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(exercise.name).font(Theme.font(17, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Text(LiftText.mode(exercise.loadMode).lowercased()).font(.caption)
                if exercise.sets.isEmpty {
                    Button { swapping = exercise } label: {
                        Image(systemName: "arrow.left.arrow.right")
                            .frame(width: 40, height: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Swap \(exercise.name) for today")
                }
                Menu {
                    Button { history = exercise } label: { Label("History", systemImage: "clock.arrow.circlepath") }
                    Button { noting = exercise } label: {
                        Label(note == nil ? "Add a note" : "Change the note", systemImage: "square.and.pencil")
                    }
                    if exercise.pair != nil {
                        Button { data.changeLift(workout, "Ending the superset") { try $0.unpair(exercise.id) } } label: {
                            Label("End the superset", systemImage: "xmark.circle")
                        }
                    } else if let next = workout.exercises.drop(while: { $0.id != exercise.id }).dropFirst().first {
                        Button { data.changeLift(workout, "Making a superset") { try $0.pairWithNext(exercise.id) } } label: {
                            Label("Superset with \(next.name)", systemImage: "link")
                        }
                    }
                    Button("Remove from this session", role: .destructive) {
                        if exercise.sets.isEmpty { remove(exercise) } else { removing = exercise }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .frame(width: 44, height: 32)
                        .contentShape(Rectangle())
                        .accessibilityLabel("\(exercise.name) options")
                }
            }
            if let planned = exercise.insteadOf {
                Text("Today only, in place of \(planned)").font(.caption).foregroundStyle(Theme.text2)
            }
            if let partner = Superset.partner(of: exercise, in: workout.exercises) {
                Label("Superset with \(partner.name)", systemImage: "link").font(.caption).foregroundStyle(Theme.sleep)
            }
            if let note {
                Button { noting = exercise } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "square.and.pencil").font(.caption).foregroundStyle(Theme.text2)
                        Text(note).font(Theme.font(14)).foregroundStyle(Theme.text)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Your note: \(note)")
                .accessibilityHint("Changes the note")
            }
        }
        .textCase(nil)
    }

    private func footer(_ exercise: LiftExercise, last: LiftExercise?) -> String {
        var parts = ["Rest \(LiftText.rest(LiftPlan.rest(exercise, in: split))) after each set."]
        if let partner = Superset.partner(of: exercise, in: workout.exercises) {
            let rest = max(LiftPlan.rest(exercise, in: split), LiftPlan.rest(partner, in: split))
            parts = ["No rest before \(partner.name); rest \(LiftText.rest(rest)) after both."]
        }
        if let range = LiftPlan.repRange(exercise, in: split) {
            let aim = range.aim(today: exercise.working, last: last?.working ?? [], planned: planned(exercise, last: last), unit: exercise.unit)
            parts = [LiftText.aim(range, aim, unit: exercise.unit)]
        } else if let last, let beat = LiftProgress.nextToBeat(exercise, last) {
            parts.append("Set \(exercise.working.count + 1) last time: \(LiftText.set(beat, mode: exercise.loadMode)).")
        }
        if let set = exercise.working.last, let left = set.repsLeft {
            parts.append("Set \(exercise.working.count): \(LiftText.left(left)).")
        }
        if exercise.sets.isEmpty, !exercise.equipmentNote.isEmpty { parts.insert(exercise.equipmentNote + ".", at: 0) }
        return parts.joined(separator: " ")
    }

    /// Column widths, growing at half the text's pace so last time keeps its room.
    private var column: (number: CGFloat, load: CGFloat, reps: CGFloat) {
        let scale = (1 + textScale) / 2
        return (number: 30 * scale, load: 68 * scale, reps: 48 * scale)
    }

    private func columns(unit: LoadUnit) -> some View {
        HStack(spacing: 8) {
            Text("Set").frame(width: column.number, alignment: .leading)
            Text("Last time").frame(maxWidth: .infinity, alignment: .leading)
            Text(unit.rawValue).frame(width: column.load, alignment: .leading)
            Text("Reps").frame(width: column.reps, alignment: .leading)
            Text("").frame(width: 44)
        }
        .font(.caption)
        .foregroundStyle(Theme.text2)
        .accessibilityHidden(true)
    }

    private func lastText(_ last: LiftExercise?, index: Int, mode: LoadMode) -> String {
        guard let sets = last?.working, sets.indices.contains(index) else { return "—" }
        return LiftText.set(sets[index], mode: mode)
    }

    private func doneRow(_ set: LiftSet, exercise: LiftExercise, last: LiftExercise?) -> some View {
        let number = LiftText.number(set, in: exercise)
        let before = LiftPlan.lastTime(set, of: exercise, last: last).map { LiftText.set($0, mode: exercise.loadMode) } ?? "—"
        let name = set.isWarmUp ? "Warm-up" : "Set \(number)"
        return Button {
            editLoad = LiftText.load(set.load)
            editReps = "\(set.reps)"
            editing = SetEdit(exercise: exercise, set: set)
        } label: {
            HStack(spacing: 8) {
                Text(number).frame(width: column.number, alignment: .leading)
                Text(before).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(LiftText.load(set.load)).frame(width: column.load, alignment: .leading)
                Text("\(set.reps)").frame(width: column.reps, alignment: .leading)
                Image(systemName: "checkmark").foregroundStyle(Theme.accent).frame(width: 44)
            }
            .font(Theme.number(15, weight: .regular))
            .opacity(set.isWarmUp ? 0.5 : 0.75)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(LiftText.set(set, mode: exercise.loadMode)), logged")
        .accessibilityHint("Corrects it")
        .accessibilityAddTraits(.isButton)
    }

    /// The exercise whose next set is open, as `LiftPlan.current` chooses.
    private func current(_ lasts: [UUID: LiftExercise]) -> UUID? {
        LiftPlan.current(workout, dropping: dropping) { planned($0, last: lasts[$0.id]) }
    }

    /// Last time's matching set or warm-up; nil when there was none.
    private func before(_ exercise: LiftExercise, last: LiftExercise?) -> String? {
        let sets = (isWarmingUp(exercise) ? last?.warmUps : last?.working) ?? []
        let index = isWarmingUp(exercise) ? exercise.warmUps.count : exercise.working.count
        return sets.indices.contains(index) ? LiftText.set(sets[index], mode: exercise.loadMode) : nil
    }

    private func nextBlock(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) -> some View {
        let id = exercise.id
        let warmUp = isWarmingUp(exercise)
        let drop = dropping == id
        return NextSetBlock(
            title: warmUp ? "Warm-up" : drop ? "Drop set" : "Set \(exercise.working.count + 1)", isWarmUp: warmUp, isDrop: drop,
            last: before(exercise, last: last), unit: exercise.unit,
            load: Binding(get: { loadText[id] ?? "" }, set: { loadText[id] = $0 }),
            reps: Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0 }),
            suggestion: suggestion, focus: $focus, loadField: .load(id), repsField: .reps(id),
            toggleWarmUp: { toggleWarmUp(id) },
            step: { isLoad, up in change(exercise, entered(exercise, suggestion: suggestion), isLoad: isLoad, up: up) },
            log: { log(exercise, last: last, suggestion: suggestion) },
            logDrop: warmUp ? nil : { log(exercise, last: last, suggestion: suggestion, thenDrop: true) }
        )
        .listRowBackground(Theme.surface.overlay(Theme.accent.opacity(0.14)))
        .id(Self.nextSetID)
    }

    private func nextRow(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) -> some View {
        let id = exercise.id
        let index = exercise.working.count
        let warmUp = isWarmingUp(exercise)
        let before = self.before(exercise, last: last) ?? "—"
        return HStack(spacing: 8) {
            Button { toggleWarmUp(id) } label: {
                Text(warmUp ? "W" : "\(index + 1)").foregroundStyle(warmUp ? Theme.yellow : Theme.text)
                    .frame(width: column.number, height: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(warmUp ? "Warm-up" : "Set \(index + 1)")
            .accessibilityHint(warmUp ? "Makes it a counted set" : "Makes it a warm-up")
            Text(before).font(Theme.number(15, weight: .regular)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.6).padding(.trailing, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("Load", text: Binding(get: { loadText[id] ?? "" }, set: { loadText[id] = $0 }),
                      prompt: Text(suggestion.map { LiftText.load($0.load) } ?? exercise.unit.rawValue))
                .keyboardType(.decimalPad)
                .focused($focus, equals: .load(id))
                .frame(width: column.load)
            TextField("Reps", text: Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0 }),
                      prompt: Text(suggestion.map { "\($0.reps)" } ?? "reps"))
                .keyboardType(.numberPad)
                .focused($focus, equals: .reps(id))
                .frame(width: column.reps)
            Button { log(exercise, last: last, suggestion: suggestion) } label: {
                Image(systemName: "checkmark.circle").font(Theme.font(30)).foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(warmUp ? "Log warm-up" : "Log set \(index + 1)")
        }
        .font(Theme.number(17, weight: .semibold))
        .frame(minHeight: 48)
        .listRowBackground(Theme.surface)
    }

    private func laterRow(index: Int, last: LiftExercise?, mode: LoadMode) -> some View {
        HStack(spacing: 8) {
            Text("\(index + 1)").frame(width: column.number, alignment: .leading)
            Text(lastText(last, index: index, mode: mode)).frame(maxWidth: .infinity, alignment: .leading)
            Text("").frame(width: column.load)
            Text("").frame(width: column.reps)
            Text("").frame(width: 44)
        }
        .font(Theme.number(15, weight: .regular))
        .foregroundStyle(Theme.text2)
    }

    // MARK: Actions

    /// Makes the next set a warm-up or a counted set; an open drop set goes back to a straight set.
    private func toggleWarmUp(_ id: UUID) {
        if dropping == id {
            dropping = nil
            loadText[id] = nil
        } else if warmingUp.remove(id) == nil {
            warmingUp.insert(id)
        }
        Haptics.tick()
    }

    /// Logs the next set. A warm-up starts no rest; with `thenDrop` a drop set opens with none.
    private func log(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?, thenDrop: Bool = false) {
        let values = entered(exercise, suggestion: suggestion)
        guard let load = values.load else {
            refuse(exercise, "Type the weight you lifted; 0 if there was none.")
            return
        }
        guard let reps = values.reps, reps > 0 else {
            refuse(exercise, "Type how many reps you did.")
            return
        }
        problem = nil
        let warmUp = isWarmingUp(exercise)
        let drop = dropping == exercise.id && !warmUp
        var set: LiftSet?
        let logged = data.changeLift(workout, warmUp ? "Logging the warm-up" : "Logging the set") {
            set = try $0.addSet(to: exercise.id, reps: reps, load: load, at: .now, warmUp: warmUp, drop: drop)
        }
        guard logged else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        loadText[exercise.id] = nil
        repsText[exercise.id] = nil
        focus = nil
        guard !warmUp else {
            warmingUp.remove(exercise.id)
            return
        }
        if thenDrop {
            dropping = exercise.id
            endRest()
            return
        }
        dropping = nil
        var done = exercise
        if let set { done.sets.append(set) }
        let more = done.working.count < planned(exercise, last: last)
        let partner = Superset.partner(of: exercise, in: workout.exercises)
        let next: LiftExercise? = partner.flatMap { $0.working.count < done.working.count ? $0 : nil }
            ?? (more ? exercise : workout.exercises.first(where: { other in
                other.id != exercise.id && other.working.count < planned(other, last: nil)
            }))
        let seconds = LiftPlan.restAfter(done, in: workout, split: split) { planned($0, last: nil) }
        startRest(seconds, next: next?.name ?? exercise.name)
    }

    private func refuse(_ exercise: LiftExercise, _ text: String) {
        problem = Problem(exerciseID: exercise.id, text: text)
        Haptics.refused()
    }

    private func correct(_ edit: SetEdit, warmUp: Bool) {
        guard let load = FoodForm.number(editLoad), let reps = Int(editReps.trimmingCharacters(in: .whitespaces)), reps > 0 else {
            refuse(edit.exercise, "The set is unchanged: the weight and reps both need a number.")
            return
        }
        problem = nil
        let saved = data.changeLift(workout, "Correcting the set") {
            try $0.updateSet(edit.set.id, in: edit.exercise.id, reps: reps, load: load, warmUp: warmUp)
        }
        if saved { Haptics.saved() } else { Haptics.refused() }
    }

    private func keepAwake(_ awake: Bool) {
        UIApplication.shared.isIdleTimerDisabled = awake
    }

    /// Swaps today's exercise and offers Undo; true closes the swap sheet.
    private func swap(_ exercise: LiftExercise, for choice: LiftSplit.Exercise) -> Bool {
        var replaced: LiftExercise?
        guard data.changeLift(workout, "Swapping \(exercise.name)", { replaced = try $0.swap(exercise.id, for: choice) }),
              let planned = replaced else {
            Haptics.refused()
            return false
        }
        Haptics.saved()
        extraSets[exercise.id] = nil
        warmingUp.remove(exercise.id)
        toast = UndoToast(text: "\(choice.name) in place of \(planned.name) today") { [data, workout] in
            data.changeLift(workout, "Undoing the swap") { try $0.unswap(exercise.id, back: planned) }
        }
        return true
    }

    private func remove(_ exercise: LiftExercise) {
        data.changeLift(workout, "Removing \(exercise.name)") { try $0.skip(exercise.id) }
    }

    private func finish() {
        focus = nil
        if workout.isEmpty { endingEmpty = true } else { onFinish(workout) }
    }

    private func planned(_ exercise: LiftExercise, last: LiftExercise?) -> Int {
        LiftPlan.plannedSets(exercise, in: split, last: last) + extraSets[exercise.id, default: 0]
    }

    /// Last time's sets for each exercise of the session, from the newest comparable session.
    private func lastTimes() -> [UUID: LiftExercise] {
        var result: [UUID: LiftExercise] = [:]
        for exercise in workout.exercises {
            if let session = LiftProgress.history(of: exercise, in: lifts.finished).first { result[exercise.id] = session.exercise }
        }
        return result
    }

    // MARK: Rest

    private var restEndDate: Date? {
        restEnds > 0 ? Date(timeIntervalSince1970: restEnds) : nil
    }

    private func startRest(_ seconds: Int, next: String) {
        guard seconds > 0 else {
            endRest()
            return
        }
        let end = Date.now.addingTimeInterval(TimeInterval(seconds))
        restEnds = end.timeIntervalSince1970
        restLength = seconds
        schedule(end, next: next)
    }

    private func moveRest(by seconds: TimeInterval) {
        guard let end = restEndDate else { return }
        let moved = end.addingTimeInterval(seconds)
        guard moved > .now else {
            endRest()
            return
        }
        restEnds = moved.timeIntervalSince1970
        restLength = max(1, restLength + Int(seconds))
        schedule(moved, next: workout.exercises.first { $0.working.count < planned($0, last: nil) }?.name ?? name)
    }

    /// Vibrates as the rest runs out, unless the app was away at that moment.
    private func signalRestEnd() async {
        guard let end = restEndDate, end > .now else { return }
        do { try await Task.sleep(for: .seconds(end.timeIntervalSinceNow)) } catch { return }
        if abs(end.timeIntervalSinceNow) < 2 { Haptics.restEnded() }
    }

    private func endRest() {
        restEnds = 0
        restLength = 0
        RestAlerts.shared.cancel()
    }

    private func schedule(_ end: Date, next: String) {
        let data = data
        RestAlerts.shared.schedule(at: end, next: next) { data.report($0) }
    }
}
