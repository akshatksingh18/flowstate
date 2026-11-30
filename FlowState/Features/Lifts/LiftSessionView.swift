import SwiftUI
import UIKit

/// The session in progress, as accepted: a header with the rest ring, the session's time and set
/// count, and Finish; then each exercise's set table. The next set's fields show the set before
/// it (or last time's) in grey: ✓ logs it as shown, or type over a field first. Tapping a logged
/// set corrects it. The screen stays on while the session is in view.
struct LiftSessionView: View {
    let data: ScreenData
    let workout: LiftWorkout
    let lifts: ScreenData.Lifts
    let onFinish: (LiftWorkout) -> Void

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
    @State private var loadText: [UUID: String] = [:]
    @State private var repsText: [UUID: String] = [:]
    @State private var extraSets: [UUID: Int] = [:]
    @State private var adjustingRest = false
    @State private var adding = false
    @State private var removing: LiftExercise?
    @State private var discarding = false
    @State private var endingEmpty = false
    @State private var problem: Problem?
    @State private var editing: SetEdit?
    @State private var editLoad = ""
    @State private var editReps = ""

    private var split: LiftSplit? { lifts.splits.first { $0.id == workout.splitID } }
    private var name: String { workout.splitName ?? "Session" }

    var body: some View {
        let lasts = lastTimes()
        List {
            Section {
                headerRow(lasts)
            } footer: {
                if Date.now.timeIntervalSince(workout.lastActivity) > LiftWorkout.inactivityLimit {
                    Text("Nothing logged for over an hour. Finish the session if you're done.").foregroundStyle(Theme.text2)
                } else {
                    Text("Tap ✓ when a set is done. The ring counts your rest; tap it to change or skip it. Tap a logged set to correct it.")
                        .foregroundStyle(Theme.text2)
                }
            }
            .listRowBackground(Theme.surface)
            ForEach(workout.exercises) { exercise in
                exerciseSection(exercise, last: lasts[exercise.id])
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
        .onAppear { keepAwake(isCurrent) }
        .onChange(of: isCurrent) { _, current in keepAwake(current) }
        .onDisappear { keepAwake(false) }
        .task(id: restEnds) { await signalRestEnd() }
        .alert(editing.map { "Correct \($0.exercise.name)" } ?? "", isPresented: Binding(
            get: { editing != nil }, set: { if !$0 { editing = nil } }
        ), presenting: editing) { edit in
            TextField("Load in \(edit.exercise.unit.rawValue)", text: $editLoad).keyboardType(.decimalPad)
            TextField("Reps", text: $editReps).keyboardType(.numberPad)
            Button("Save") { correct(edit) }
            Button("Cancel", role: .cancel) {}
        } message: { edit in
            Text("Load in \(edit.exercise.unit.rawValue), then reps.")
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focus = nil }
            }
        }
        .confirmationDialog("Rest", isPresented: $adjustingRest, titleVisibility: .visible) {
            Button("−15 s") { moveRest(by: -LiftPlan.restStep) }
            Button("+15 s") { moveRest(by: LiftPlan.restStep) }
            Button("Skip rest", role: .destructive) { endRest() }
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
        .sheet(isPresented: $adding) {
            AddExerciseView(
                doneBefore: LiftPlan.doneBefore(lifts.finished, splits: lifts.splits),
                finished: lifts.finished,
                action: "Add"
            ) { exercise in
                data.changeLift(workout, "Adding \(exercise.name)") {
                    _ = try $0.addExercise(exercise.name, loadMode: exercise.loadMode, unit: exercise.unit,
                                           equipmentNote: exercise.equipmentNote)
                }
            }
        }
    }

    // MARK: Header

    private func headerRow(_ lasts: [UUID: LiftExercise]) -> some View {
        let planned = workout.exercises.reduce(0) { $0 + self.planned($1, last: lasts[$1.id]) }
        let done = workout.setCount
        return TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let left = LiftPlan.restLeft(endsAt: restEndDate, now: now)
            let resting = left > 0
            HStack(spacing: 14) {
                Button { if resting { adjustingRest = true } } label: {
                    ScoreRing(fraction: resting && restLength > 0 ? left / Double(restLength) : 0, color: Theme.accent, size: 76,
                              text: resting ? LiftText.rest(Int(left.rounded(.up))) : "—", sub: "rest")
                }
                .buttonStyle(.plain)
                .accessibilityHint(resting ? "Change or skip the rest" : "")
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(name) · \(LiftText.minutes(from: workout.startedAt, to: now)) min")
                        .font(.system(size: 16, weight: .semibold)).lineLimit(1)
                    Text(statusLine(left: left, done: done, planned: planned))
                        .font(.system(size: 13)).foregroundStyle(Theme.text2)
                    MeterBar(fraction: Double(done) / Double(max(planned, 1)), color: Theme.accent, width: 140)
                }
                Spacer(minLength: 0)
                Button("Finish") { finish() }
                    .buttonStyle(.bordered)
                    .tint(Theme.accent)
            }
            .padding(.vertical, 6)
        }
    }

    private func statusLine(left: TimeInterval, done: Int, planned: Int) -> String {
        let sets = "\(done) of \(planned) sets"
        guard left > 0 else { return sets }
        return "Rest \(LiftText.rest(Int(left.rounded(.up)))) of \(LiftText.rest(restLength)) · \(sets)"
    }

    // MARK: Exercises

    private func exerciseSection(_ exercise: LiftExercise, last: LiftExercise?) -> some View {
        let planned = self.planned(exercise, last: last)
        let suggestion = LiftPlan.suggestion(exercise, last: last)
        return Section {
            columns(unit: exercise.unit)
                .listRowBackground(Theme.surface)
            ForEach(exercise.sets) { set in
                doneRow(index: exercise.sets.firstIndex(where: { $0.id == set.id }) ?? 0, set: set, exercise: exercise, last: last)
                    .listRowBackground(Theme.surface)
                    .swipeActions {
                        Button("Delete", role: .destructive) {
                            data.changeLift(workout, "Deleting the set") { try $0.removeSet(set.id, from: exercise.id) }
                        }
                    }
            }
            if exercise.sets.count < planned {
                nextRow(exercise, last: last, suggestion: suggestion)
            }
            if let problem, problem.exerciseID == exercise.id {
                Text(problem.text).font(.caption).foregroundStyle(Theme.red).listRowBackground(Theme.surface)
            }
            if exercise.sets.count + 1 < planned {
                ForEach(exercise.sets.count + 1 ..< planned, id: \.self) { index in
                    laterRow(index: index, last: last, mode: exercise.loadMode)
                        .listRowBackground(Theme.surface)
                }
            }
            Button {
                extraSets[exercise.id, default: 0] += 1
            } label: {
                Label("Add set", systemImage: "plus").font(.system(size: 14))
            }
            .buttonStyle(.borderless)
            .listRowBackground(Theme.surface)
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(exercise.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Theme.text)
                Spacer(minLength: 8)
                Text(LiftText.mode(exercise.loadMode).lowercased()).font(.caption)
                Menu {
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
            .textCase(nil)
        } footer: {
            Text(footer(exercise, last: last)).foregroundStyle(Theme.text2)
        }
    }

    private func footer(_ exercise: LiftExercise, last: LiftExercise?) -> String {
        var parts = ["Rest \(LiftText.rest(LiftPlan.rest(exercise, in: split))) after each set."]
        if let last, let beat = LiftProgress.nextToBeat(exercise, last) {
            parts.append("Set \(exercise.sets.count + 1) last time: \(LiftText.set(beat, mode: exercise.loadMode)).")
        }
        if exercise.sets.isEmpty, !exercise.equipmentNote.isEmpty { parts.insert(exercise.equipmentNote + ".", at: 0) }
        return parts.joined(separator: " ")
    }

    private func columns(unit: LoadUnit) -> some View {
        HStack(spacing: 8) {
            Text("Set").frame(width: 30, alignment: .leading)
            Text("Last time").frame(maxWidth: .infinity, alignment: .leading)
            Text(unit.rawValue).frame(width: 64, alignment: .leading)
            Text("Reps").frame(width: 48, alignment: .leading)
            Text("").frame(width: 44)
        }
        .font(.caption)
        .foregroundStyle(Theme.text2)
        .accessibilityHidden(true)
    }

    private func lastText(_ last: LiftExercise?, index: Int, mode: LoadMode) -> String {
        guard let last, last.sets.indices.contains(index) else { return "—" }
        return LiftText.set(last.sets[index], mode: mode)
    }

    private func doneRow(index: Int, set: LiftSet, exercise: LiftExercise, last: LiftExercise?) -> some View {
        Button {
            editLoad = LiftText.load(set.load)
            editReps = "\(set.reps)"
            editing = SetEdit(exercise: exercise, set: set)
        } label: {
            HStack(spacing: 8) {
                Text("\(index + 1)").frame(width: 30, alignment: .leading)
                Text(lastText(last, index: index, mode: exercise.loadMode)).foregroundStyle(Theme.text2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(LiftText.load(set.load)).frame(width: 64, alignment: .leading)
                Text("\(set.reps)").frame(width: 48, alignment: .leading)
                Image(systemName: "checkmark").foregroundStyle(Theme.accent).frame(width: 44)
            }
            .font(Theme.number(15, weight: .regular))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Set \(index + 1), \(LiftText.set(set, mode: exercise.loadMode)), logged")
        .accessibilityHint("Corrects it")
        .accessibilityAddTraits(.isButton)
    }

    private func nextRow(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) -> some View {
        let id = exercise.id
        let index = exercise.sets.count
        return HStack(spacing: 8) {
            Text("\(index + 1)").frame(width: 30, alignment: .leading)
            Text(lastText(last, index: index, mode: exercise.loadMode)).foregroundStyle(Theme.text2)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("Load", text: Binding(get: { loadText[id] ?? "" }, set: { loadText[id] = $0 }),
                      prompt: Text(suggestion.map { LiftText.load($0.load) } ?? exercise.unit.rawValue))
                .keyboardType(.decimalPad)
                .focused($focus, equals: .load(id))
                .frame(width: 64)
            TextField("Reps", text: Binding(get: { repsText[id] ?? "" }, set: { repsText[id] = $0 }),
                      prompt: Text(suggestion.map { "\($0.reps)" } ?? "reps"))
                .keyboardType(.numberPad)
                .focused($focus, equals: .reps(id))
                .frame(width: 48)
            Button { log(exercise, last: last, suggestion: suggestion) } label: {
                Image(systemName: "checkmark.circle").font(.system(size: 26)).foregroundStyle(Theme.accent)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Log set \(index + 1)")
        }
        .font(Theme.number(15, weight: .regular))
        .listRowBackground(Theme.accent.opacity(0.08))
    }

    private func laterRow(index: Int, last: LiftExercise?, mode: LoadMode) -> some View {
        HStack(spacing: 8) {
            Text("\(index + 1)").frame(width: 30, alignment: .leading)
            Text(lastText(last, index: index, mode: mode)).frame(maxWidth: .infinity, alignment: .leading)
            Text("").frame(width: 64)
            Text("").frame(width: 48)
            Text("").frame(width: 44)
        }
        .font(Theme.number(15, weight: .regular))
        .foregroundStyle(Theme.text2)
    }

    // MARK: Actions

    private func log(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) {
        let loadEntry = (loadText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        let repsEntry = (repsText[exercise.id] ?? "").trimmingCharacters(in: .whitespaces)
        let load = loadEntry.isEmpty ? suggestion?.load : FoodForm.number(loadEntry)
        let reps = repsEntry.isEmpty ? suggestion?.reps : Int(repsEntry)
        guard let load else {
            refuse(exercise, "Type the weight you lifted; 0 if there was none.")
            return
        }
        guard let reps, reps > 0 else {
            refuse(exercise, "Type how many reps you did.")
            return
        }
        problem = nil
        let logged = data.changeLift(workout, "Logging the set") {
            _ = try $0.addSet(to: exercise.id, reps: reps, load: load, at: .now)
        }
        guard logged else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        loadText[exercise.id] = nil
        repsText[exercise.id] = nil
        focus = nil
        let more = exercise.sets.count + 1 < planned(exercise, last: last)
        let next: LiftExercise? = more ? exercise : workout.exercises.first(where: { other in
            other.id != exercise.id && other.sets.count < planned(other, last: nil)
        })
        startRest(after: exercise, next: next?.name ?? exercise.name)
    }

    private func refuse(_ exercise: LiftExercise, _ text: String) {
        problem = Problem(exerciseID: exercise.id, text: text)
        Haptics.refused()
    }

    private func correct(_ edit: SetEdit) {
        guard let load = FoodForm.number(editLoad), let reps = Int(editReps.trimmingCharacters(in: .whitespaces)), reps > 0 else {
            refuse(edit.exercise, "The set is unchanged: the weight and reps both need a number.")
            return
        }
        problem = nil
        let saved = data.changeLift(workout, "Correcting the set") {
            try $0.updateSet(edit.set.id, in: edit.exercise.id, reps: reps, load: load)
        }
        if saved { Haptics.saved() } else { Haptics.refused() }
    }

    private func keepAwake(_ awake: Bool) {
        UIApplication.shared.isIdleTimerDisabled = awake
    }

    private func remove(_ exercise: LiftExercise) {
        data.changeLift(workout, "Removing \(exercise.name)") { try $0.skip(exercise.id) }
    }

    private func finish() {
        focus = nil
        if workout.setCount == 0 { endingEmpty = true } else { onFinish(workout) }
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

    private func startRest(after exercise: LiftExercise, next: String) {
        let seconds = LiftPlan.rest(exercise, in: split)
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
        schedule(moved, next: workout.exercises.first { $0.sets.count < planned($0, last: nil) }?.name ?? name)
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
