import Foundation
import HealthKit
import WorkoutKit

/// The diagnostic screen's test workout for the Watch's Workout app: an outdoor run of a 5 min
/// warm-up, 20 min and a 5 min cool-down named "FlowState test", planned for tomorrow at 07:00.
/// Pure: building, dating and finding it touch no scheduler.
enum PlannedWorkout {
    static let name = "FlowState test"
    static let hour = 7

    static func plan(id: UUID = UUID()) -> WorkoutPlan {
        let run = CustomWorkout(
            activity: .running,
            location: .outdoor,
            displayName: name,
            warmup: WorkoutStep(goal: .time(5, .minutes), alert: nil, displayName: "Warm-up"),
            blocks: [IntervalBlock(steps: [IntervalStep(.work, goal: .time(20, .minutes), alert: nil)], iterations: 1)],
            cooldown: WorkoutStep(goal: .time(5, .minutes), alert: nil, displayName: "Cool-down")
        )
        return WorkoutPlan(.custom(run), id: id)
    }

    /// Tomorrow at 07:00 in `calendar`, as the date components the scheduler takes.
    static func tomorrowMorning(after now: Date, calendar: Calendar) -> DateComponents? {
        guard let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)),
              let morning = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: tomorrow)
        else { return nil }
        return calendar.dateComponents([.year, .month, .day, .hour, .minute], from: morning)
    }

    /// The scheduled workouts that are this test, by name, so one left by an earlier launch is found too.
    static func ours(in scheduled: [ScheduledWorkoutPlan]) -> [ScheduledWorkoutPlan] {
        scheduled.filter { custom($0.plan)?.displayName == name }
    }

    /// "Outdoor run: 5 + 20 + 5 min", from the plan itself, so the screen shows what was sent.
    static func summary(_ plan: WorkoutPlan) -> String {
        guard let run = custom(plan) else { return "Not a custom workout" }
        var steps: [WorkoutStep] = []
        if let warmup = run.warmup { steps.append(warmup) }
        for block in run.blocks {
            for _ in 0..<max(0, block.iterations) { steps += block.steps.map(\.step) }
        }
        if let cooldown = run.cooldown { steps.append(cooldown) }
        let parts = steps.map { step in minutes(step.goal).map { String(format: "%.0f", $0) } ?? "?" }
        let place = run.location == .outdoor ? "Outdoor" : "Indoor"
        let activity = run.activity == .running ? "run" : "workout"
        return "\(place) \(activity): \(parts.joined(separator: " + ")) min"
    }

    /// A time goal in minutes; nil for any other goal.
    static func minutes(_ goal: WorkoutGoal) -> Double? {
        guard case .time(let value, let unit) = goal else { return nil }
        return Measurement(value: value, unit: unit).converted(to: .minutes).value
    }

    static func custom(_ plan: WorkoutPlan) -> CustomWorkout? {
        guard case .custom(let run) = plan.workout else { return nil }
        return run
    }
}
