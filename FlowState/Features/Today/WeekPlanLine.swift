import Foundation

/// Today's lines from the week plan: a lift day with the split's next workout, a run day with its
/// length, or what is done, each with the week's count. Runs are Health running workouts and
/// treadmill sessions with a run part. Pure.
enum WeekPlanLine {
    static func lines(
        _ plan: WeekPlan, finished: [LiftWorkout], splits: [LiftSplit], history: [DailyInputs], treadmill: [TreadmillSession],
        now: Date, weekday: Int, calendar: Calendar = .current
    ) -> [String] {
        statuses(plan, finished: finished, history: history, treadmill: treadmill,
                 now: now, weekday: weekday, calendar: calendar).map { status in
            plan.line(status, liftName: LiftPlan.next(splits, finished: finished)?.name)
        }
    }

    static func statuses(_ plan: WeekPlan, finished: [LiftWorkout], history: [DailyInputs],
                         treadmill: [TreadmillSession], now: Date, weekday: Int,
                         calendar: Calendar = .current) -> [WeekPlan.Status] {
        guard !plan.isEmpty else { return [] }
        let today = Day(now, calendar: calendar)
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let thisWeek = { (date: Date) in
            let day = Day(date, calendar: calendar)
            return day >= start && day <= today
        }
        let lifts = finished.filter { !$0.isActive && thisWeek($0.startedAt) }
        let liftDays = Set(lifts.map { Day($0.startedAt, calendar: calendar) })
        var runDays: [Day] = history.filter { $0.day >= start && $0.day <= today }
            .flatMap { inputs in inputs.workouts.filter { $0.activity == WorkoutRecord.running }.map { _ in inputs.day } }
        runDays += treadmill.filter { !$0.isActive && thisWeek($0.startedAt) && $0.segments.contains { $0.mode == .run } }
            .map { Day($0.startedAt, calendar: calendar) }
        var lines: [WeekPlan.Status] = []
        if let lift = plan.status(.lift, done: lifts.count, doneToday: liftDays.contains(today), today: today, weekday: weekday, calendar: calendar) {
            lines.append(lift)
        }
        if let run = plan.status(.run, done: runDays.count, doneToday: runDays.contains(today), today: today, weekday: weekday, calendar: calendar) {
            lines.append(run)
        }
        return lines
    }
}
