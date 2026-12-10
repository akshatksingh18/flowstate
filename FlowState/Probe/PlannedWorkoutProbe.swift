import Foundation
import Observation
// WorkoutKit's AuthorizationState is a plain enum not yet marked Sendable.
@preconcurrency import WorkoutKit

/// Whether this signed build may put a planned workout in the Watch's Workout app (WorkoutKit's
/// `WorkoutScheduler`): asks permission, schedules `PlannedWorkout` for tomorrow at 07:00, reads
/// the schedule back and removes the test again. Every step reports its outcome; scheduling and
/// removing return nothing, so the read-back is what proves them.
@MainActor
@Observable
final class PlannedWorkoutProbe {
    static let shared = PlannedWorkoutProbe()

    private(set) var support = PlannedWorkoutProbe.supportText()
    private(set) var authorization = "Not read yet"
    private(set) var scheduling = "Not tried yet"
    private(set) var readBack = "Not read yet"
    private(set) var removal = "Not tried yet"
    /// The test workouts the last read-back found, so Remove has something to remove.
    private(set) var found: [ScheduledWorkoutPlan] = []
    private(set) var isBusy = false

    private let scheduler = WorkoutScheduler.shared

    /// Reads the permission without asking, for when the section appears.
    func readPermission() async {
        let state = await scheduler.authorizationState
        authorization = Self.text(state)
    }

    /// Asks permission, schedules the test workout and reads the schedule back.
    func run(now: Date = .now, calendar: Calendar = .current) async {
        isBusy = true
        defer { isBusy = false }
        guard WorkoutScheduler.isSupported else {
            scheduling = "Not tried: this device does not support scheduled workouts"
            return
        }
        let state = await scheduler.requestAuthorization()
        authorization = Self.text(state)
        guard state == .authorized else {
            scheduling = "Not tried: permission is \(Self.text(state).lowercased())"
            return
        }
        guard let date = PlannedWorkout.tomorrowMorning(after: now, calendar: calendar) else {
            scheduling = "Not tried: tomorrow at 07:00 could not be worked out in this calendar"
            return
        }
        let plan = PlannedWorkout.plan()
        await scheduler.schedule(plan, at: date)
        scheduling = "Sent \(PlannedWorkout.summary(plan)) for \(Self.text(date, calendar))"
        await read(calendar: calendar)
        if !found.contains(where: { $0.plan.id == plan.id }) {
            scheduling += "; it did not read back, so the system dropped it"
        }
    }

    /// Reads what FlowState has scheduled and keeps the test workouts among it.
    func read(calendar: Calendar = .current) async {
        let scheduled = await scheduler.scheduledWorkouts
        found = PlannedWorkout.ours(in: scheduled)
        let tests = found.map { "\(Self.text($0.date, calendar))\($0.complete ? ", done" : "")" }
        readBack = "\(scheduled.count) scheduled by FlowState (at most \(WorkoutScheduler.maxAllowedScheduledWorkoutCount)); "
            + (tests.isEmpty ? "no FlowState test" : "FlowState test at \(tests.joined(separator: ", "))")
    }

    /// Removes every test workout the read-back found, then reads again to prove it.
    func removeTests(calendar: Calendar = .current) async {
        isBusy = true
        defer { isBusy = false }
        await read(calendar: calendar)
        guard !found.isEmpty else {
            removal = "Nothing to remove: no FlowState test is scheduled"
            return
        }
        let count = found.count
        for scheduled in found {
            await scheduler.remove(scheduled.plan, at: scheduled.date)
        }
        await read(calendar: calendar)
        removal = found.isEmpty
            ? "Removed \(count) and read back none"
            : "Asked to remove \(count), but \(found.count) still read back"
    }

    private static func supportText() -> String {
        WorkoutScheduler.isSupported ? "Supported" : "Not supported on this device"
    }

    private static func text(_ state: WorkoutScheduler.AuthorizationState) -> String {
        switch state {
        case .authorized: "Allowed"
        case .denied: "Denied"
        case .notDetermined: "Not asked yet"
        case .restricted: "Restricted by the system"
        @unknown default: "Unknown (\(state.rawValue))"
        }
    }

    private static func text(_ date: DateComponents, _ calendar: Calendar) -> String {
        calendar.date(from: date)?.formatted(date: .abbreviated, time: .shortened) ?? "\(date)"
    }
}
