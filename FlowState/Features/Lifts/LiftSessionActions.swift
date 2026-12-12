import SwiftUI
import UIKit

/// What a lift session's taps do: warm-ups, logging and correcting sets, swaps and removals,
/// finishing, last time's sets, and the rest that counts down after a set.
extension LiftSessionView {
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

    /// Logs every planned set left at the values shown, with no rest after: done as planned and
    /// logged at once.
    func logSetsLeft(_ exercise: LiftExercise, last: LiftExercise?, suggestion: (load: Double, reps: Int)?) {
        let values = entered(exercise, suggestion: suggestion)
        guard let load = values.load, let reps = values.reps, reps > 0 else {
            refuse(exercise, "Type the weight and reps of the sets first.")
            return
        }
        let count = planned(exercise, last: last) - exercise.working.count
        guard count > 0 else { return }
        problem = nil
        let logged = data.changeLift(workout, "Logging the sets") {
            _ = try LiftPlan.logSetsLeft(&$0, exerciseID: exercise.id, count: count, reps: reps, load: load, at: .now)
        }
        guard logged else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        loadText[exercise.id] = nil
        repsText[exercise.id] = nil
        focus = nil
        endRest()
    }

    private func refuse(_ exercise: LiftExercise, _ text: String) {
        problem = Problem(exerciseID: exercise.id, text: text)
        Haptics.refused()
    }

    func correct(_ edit: SetEdit, warmUp: Bool) {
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

    func keepAwake(_ awake: Bool) {
        UIApplication.shared.isIdleTimerDisabled = awake
    }

    /// Swaps today's exercise and offers Undo; true closes the swap sheet.
    func swap(_ exercise: LiftExercise, for choice: LiftSplit.Exercise) -> Bool {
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

    func remove(_ exercise: LiftExercise) {
        data.changeLift(workout, "Removing \(exercise.name)") { try $0.skip(exercise.id) }
    }

    func finish() {
        focus = nil
        if workout.isEmpty { endingEmpty = true } else { onFinish(workout) }
    }

    func planned(_ exercise: LiftExercise, last: LiftExercise?) -> Int {
        LiftPlan.plannedSets(exercise, in: split, last: last) + extraSets[exercise.id, default: 0]
    }

    /// Last time's sets for each exercise of the session, from the newest comparable session.
    func lastTimes() -> [UUID: LiftExercise] {
        var result: [UUID: LiftExercise] = [:]
        for exercise in workout.exercises {
            if let session = LiftProgress.history(of: exercise, in: lifts.finished).first { result[exercise.id] = session.exercise }
        }
        return result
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
