import SwiftUI
import UIKit

/// What a lift session's taps do: warm-ups, logging and correcting sets, swaps and removals,
/// finishing, last time's sets, and the rest that counts down after a set.
extension LiftSessionView {
    /// What the rest counts down to when every planned set is done.
    private static let nothingPlanned = "add a set or finish"

    /// Makes the next set a warm-up or a counted set; an open drop set goes back to a straight set.
    func toggleWarmUp(_ id: UUID) {
        if dropping == id {
            dropping = nil
            loadText[id] = nil
        } else if warmingUp.remove(id) == nil {
            warmingUp.insert(id)
        }
        Haptics.tick()
    }

    /// Logs the next set. A warm-up starts no rest; with `thenDrop` a drop set opens with none.
    func log(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?, thenDrop: Bool = false) {
        stopHold(exercise)
        let values = entered(exercise, suggestion: suggestion)
        guard let load = values.load else {
            refuse(exercise, "Type the weight you lifted; 0 if there was none.")
            return
        }
        let sides = self.sides(exercise, left: values.reps)
        guard let reps = values.reps, reps > 0, sides.map({ $0.right > 0 }) ?? true else {
            refuse(exercise, exercise.loadMode == .timed ? "Type how many seconds you held." : "Type how many reps you did.")
            return
        }
        problem = nil
        let warmUp = isWarmingUp(exercise)
        let drop = dropping == exercise.id && !warmUp
        var updated = workout
        let logged = data.changeLift(workout, warmUp ? "Logging the warm-up" : "Logging the set") {
            try $0.addSet(to: exercise.id, reps: reps, load: load, at: .now, warmUp: warmUp, drop: drop, sides: sides)
            updated = $0
        }
        guard logged else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        loadText[exercise.id] = nil
        repsText[exercise.id] = nil
        rightText[exercise.id] = nil
        endHold()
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
        guard let done = updated.exercises.first(where: { $0.id == exercise.id }) else { return }
        let lasts = lastTimes()
        let next = LiftPlan.current(updated) { planned($0, last: lasts[$0.id]) }
        let seconds = LiftPlan.restAfter(done, in: updated, split: split) { planned($0, last: lasts[$0.id]) }
        startRest(seconds, next: updated.exercises.first { $0.id == next }?.name ?? Self.nothingPlanned)
    }

    /// Logs every planned set left at the values shown, with no rest after: done as planned and
    /// logged at once.
    func logSetsLeft(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) {
        stopHold(exercise)
        let values = entered(exercise, suggestion: suggestion)
        let sides = self.sides(exercise, left: values.reps)
        guard let load = values.load, let reps = values.reps, reps > 0, sides.map({ $0.right > 0 }) ?? true else {
            refuse(exercise, "Type the weight and \(LiftText.repsUnit(exercise.loadMode)) of the sets first.")
            return
        }
        let count = planned(exercise, last: last) - exercise.working.count
        guard count > 0 else { return }
        problem = nil
        let logged = data.changeLift(workout, "Logging the sets") {
            _ = try LiftPlan.logSetsLeft(&$0, exerciseID: exercise.id, count: count, reps: reps, load: load, sides: sides, at: .now)
        }
        guard logged else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        loadText[exercise.id] = nil
        repsText[exercise.id] = nil
        rightText[exercise.id] = nil
        endHold()
        focus = nil
        endRest()
    }

    /// Takes the exercise's message away once its numbers change.
    func clearProblem(_ id: UUID) {
        if problem?.exerciseID == id { problem = nil }
    }

    private func refuse(_ exercise: LiftExercise, _ text: String) {
        problem = Problem(exerciseID: exercise.id, text: text)
        Haptics.refused()
    }

    func correct(_ edit: SetEdit, warmUp: Bool) {
        guard let load = LiftText.typedLoad(editLoad, mode: edit.exercise.loadMode), let typed = SideReps.typed(editReps, right: edit.sides ? editRight : nil) else {
            refuse(edit.exercise, "The set is unchanged: the weight and \(LiftText.repsUnit(edit.exercise.loadMode)) both need a number.")
            return
        }
        problem = nil
        let saved = data.changeLift(workout, "Correcting the set") {
            try $0.updateSet(edit.set.id, in: edit.exercise.id, reps: typed.reps, load: load, warmUp: warmUp, sides: typed.sides)
        }
        if saved { Haptics.saved() } else { Haptics.refused() }
    }

    func keepAwake(_ awake: Bool) {
        UIApplication.shared.isIdleTimerDisabled = awake
    }

    /// Logs each side on its own from here on, or both as one: in this session and in the split.
    func setPerSide(_ on: Bool, _ exercise: LiftExercise) {
        if var split = lifts.splits.first(where: { $0.id == workout.splitID }),
           let index = split.exercises.firstIndex(where: { $0.id == exercise.splitExerciseID }) {
            split.exercises[index].perSide = on
            guard data.save(split) else { return Haptics.refused() }
        }
        rightText[exercise.id] = nil
        if data.changeLift(workout, "Changing \(exercise.name)", { try $0.setPerSide(on, for: exercise.id) }) { Haptics.tick() } else { Haptics.refused() }
    }

    /// Whether the exercise has had no new best lately and its first set today is still open.
    func isStalled(_ exercise: LiftExercise) -> Bool {
        exercise.working.isEmpty && !isWarmingUp(exercise)
            && LiftProgress.trend(LiftProgress.history(of: exercise, in: lifts.finished, excluding: workout.id)) == .stalled
    }

    /// Fills the next set with a way past a stall, to change or log like any other.
    func fill(_ exercise: LiftExercise, load: Double, reps: Int?) {
        loadText[exercise.id] = LiftText.load(load)
        repsText[exercise.id] = reps.map { "\($0)" }
        rightText[exercise.id] = nil
        clearProblem(exercise.id)
        Haptics.tick()
    }

    /// Swaps today's exercise and offers Undo; true closes the swap sheet.
    func swap(_ exercise: LiftExercise, for choice: LiftSplit.Exercise) -> Bool {
        var replaced: LiftExercise?
        let sets = planned(exercise, last: lastTimes()[exercise.id])
        guard data.changeLift(workout, "Swapping \(exercise.name)", { replaced = try $0.swap(exercise.id, for: choice, plannedSets: sets) }),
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

    func remove(_ exercise: LiftExercise) {
        data.changeLift(workout, "Removing \(exercise.name)") { try $0.skip(exercise.id) }
    }

    func finish() {
        focus = nil
        if workout.isEmpty { endingEmpty = true } else { onFinish(workout) }
    }

    func planned(_ exercise: LiftExercise, last: LiftExercise?) -> Int {
        if workout.stoppedIDs?.contains(exercise.id) == true { return exercise.working.count }
        return LiftPlan.plannedSets(exercise, in: split, last: last) + extraSets[exercise.id, default: 0]
    }

    /// Last time's sets for each exercise of the session, from the newest comparable session.
    func lastTimes() -> [UUID: LiftExercise] {
        var result: [UUID: LiftExercise] = [:]
        for exercise in workout.exercises {
            if let session = LiftProgress.history(of: exercise, in: lifts.finished).first { result[exercise.id] = session.exercise }
        }
        return result
    }

    // MARK: Timed holds

    /// When the exercise's running hold began; nil when none runs.
    func holdStart(_ exercise: LiftExercise) -> Date? {
        holdStarted > 0 && holdExercise == exercise.id.uuidString ? Date(timeIntervalSince1970: holdStarted) : nil
    }

    /// Starts timing a hold, or stops it and puts its seconds in the open set.
    func toggleHold(_ exercise: LiftExercise) {
        if !stopHold(exercise) {
            focus = nil
            endRest()
            holdExercise = exercise.id.uuidString
            holdStarted = Date.now.timeIntervalSince1970
        }
        Haptics.tick()
    }

    /// Whether the next hold timed is the right side's: the left already has its seconds.
    func timesRight(_ exercise: LiftExercise) -> Bool {
        exercise.perSide == true && !(repsText[exercise.id] ?? "").isEmpty
    }

    /// Puts a running hold's seconds in the open set, so logging mid-hold keeps the time held; false when none runs.
    @discardableResult
    func stopHold(_ exercise: LiftExercise) -> Bool {
        guard let start = holdStart(exercise) else { return false }
        let seconds = "\(max(1, Int(Date.now.timeIntervalSince(start).rounded())))"
        if timesRight(exercise) { rightText[exercise.id] = seconds } else { repsText[exercise.id] = seconds }
        clearProblem(exercise.id)
        endHold()
        return true
    }

    func endHold() {
        holdStarted = 0
        holdExercise = ""
    }

    /// Vibrates once a running hold reaches the seconds the set shows.
    func signalHold(_ exercise: LiftExercise, target: Int?) async {
        guard let start = holdStart(exercise), let target else { return }
        let left = start.addingTimeInterval(TimeInterval(target)).timeIntervalSinceNow
        guard left > 0 else { return }
        do { try await Task.sleep(for: .seconds(left)) } catch { return }
        Haptics.restEnded()
    }

    // MARK: Rest

    var restEndDate: Date? {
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

    func moveRest(by seconds: TimeInterval) {
        guard let end = restEndDate else { return }
        guard let moved = LiftPlan.movedRest(ends: end, length: restLength, by: seconds, now: .now) else {
            endRest()
            return
        }
        restEnds = moved.ends.timeIntervalSince1970
        restLength = moved.length
        updateRestTarget(current(lastTimes()))
    }

    func updateRestTarget(_ id: UUID?) {
        guard let end = restEndDate, end > .now else { return }
        schedule(end, next: workout.exercises.first { $0.id == id }?.name ?? Self.nothingPlanned)
    }

    /// Vibrates as the rest runs out, unless the app was away at that moment.
    func signalRestEnd() async {
        guard let end = restEndDate, end > .now else { return }
        do { try await Task.sleep(for: .seconds(end.timeIntervalSinceNow)) } catch { return }
        if abs(end.timeIntervalSinceNow) < 2 { Haptics.restEnded() }
    }

    func endRest() {
        restEnds = 0
        restLength = 0
        RestAlerts.shared.cancel()
    }

    private func schedule(_ end: Date, next: String) {
        let data = data
        RestAlerts.shared.schedule(at: end, next: next) { data.report($0) }
    }
}
