import Foundation
import HealthKit
// WorkoutKit's AuthorizationState is a plain enum not yet marked Sendable.
@preconcurrency import WorkoutKit

/// The week plan's runs in the Watch's Workout app (WorkoutKit's `WorkoutScheduler`): each run day
/// gets a "FlowState run" of the planned length at 07:00. Sending replaces FlowState's earlier runs;
/// the read-back says what arrived, since scheduling itself returns nothing.
@MainActor
enum WatchRuns {
    static let name = "FlowState run"
    static let hour = 7
    /// Days ahead a send covers.
    static let days = 14

    /// One run: a single timed block, outdoors or on a treadmill.
    static func plan(minutes: Int, indoor: Bool) -> WorkoutPlan {
        let run = CustomWorkout(
            activity: .running,
            location: indoor ? .indoor : .outdoor,
            displayName: name,
            warmup: nil,
            blocks: [IntervalBlock(steps: [IntervalStep(.work, goal: .time(Double(minutes), .minutes), alert: nil)], iterations: 1)],
            cooldown: nil
        )
        return WorkoutPlan(.custom(run), id: UUID())
    }

    /// The scheduled workouts that are week-plan runs, by name.
    static func ours(in scheduled: [ScheduledWorkoutPlan]) -> [ScheduledWorkoutPlan] {
        scheduled.filter { plan in
            guard case .custom(let run) = plan.plan.workout else { return false }
            return run.displayName == name
        }
    }

    /// 07:00 on `day`, as the date components the scheduler takes.
    static func components(_ day: Day, calendar: Calendar) -> DateComponents {
        DateComponents(calendar: calendar, year: day.year, month: day.month, day: day.day, hour: hour, minute: 0)
    }

    /// Asks permission when needed, removes FlowState's earlier runs, schedules one per day in
    /// `dates` and says what the read-back found.
    static func send(_ dates: [Day], minutes: Int, indoor: Bool, calendar: Calendar = .current) async -> String {
        guard WorkoutScheduler.isSupported else { return "This iPhone can't send planned workouts to a Watch." }
        let scheduler = WorkoutScheduler.shared
        let state = await scheduler.requestAuthorization()
        guard state == .authorized else {
            return "Not sent: FlowState isn't allowed to schedule workouts. Allow it in Settings → Privacy & Security → Health → FlowState."
        }
        for old in ours(in: await scheduler.scheduledWorkouts) {
            await scheduler.remove(old.plan, at: old.date)
        }
        let room = max(0, WorkoutScheduler.maxAllowedScheduledWorkoutCount - (await scheduler.scheduledWorkouts).count)
        let sending = Array(dates.prefix(room))
        for day in sending {
            await scheduler.schedule(plan(minutes: minutes, indoor: indoor), at: components(day, calendar: calendar))
        }
        let arrived = ours(in: await scheduler.scheduledWorkouts).count
        guard !sending.isEmpty else { return dates.isEmpty ? "No run days in the next 2 weeks; earlier runs removed." : "Not sent: the Watch already holds 15 planned workouts." }
        if arrived < sending.count { return "Sent \(sending.count) runs, but only \(arrived) read back." }
        return arrived == 1 ? "1 run is on the Watch's Workout app, under Scheduled." : "\(arrived) runs are on the Watch's Workout app, under Scheduled."
    }

    /// Removes every week-plan run and says how many went.
    static func clear() async -> String {
        guard WorkoutScheduler.isSupported else { return "This iPhone can't send planned workouts to a Watch." }
        let scheduler = WorkoutScheduler.shared
        let old = ours(in: await scheduler.scheduledWorkouts)
        for run in old { await scheduler.remove(run.plan, at: run.date) }
        return old.isEmpty ? "No FlowState runs were on the Watch." : "Removed \(old.count) FlowState runs from the Watch."
    }
}
