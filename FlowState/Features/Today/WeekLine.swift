import Foundation

/// The week's food, bedtimes and lifts in one line on Today; `WeekView` has the rest. Pure.
enum WeekLine {
    /// "Food 6 of 7 days · bedtime 4 of 7 · lifts 2 of 4". Bedtime waits for enough nights, and
    /// lifts without a split are a plain count.
    static func text(
        history inputs: [DailyInputs], foodDays: Set<Day>, finishedLifts: [LiftWorkout], splitCount: Int,
        now: Date, weekday: Int, calendar: Calendar = .current
    ) -> String {
        let today = Day(now, calendar: calendar)
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let week = start...today
        var parts = ["Food \(foodDays.filter { week.contains($0) }.count) of 7 days"]
        let past = inputs.filter { $0.day <= today }
        let onTime = StreaksModel.onTimeNights(past, history: ScoreHistory(past, calendar: calendar), calendar: calendar)
        if onTime.judged > 0 { parts.append("bedtime \(onTime.nights.filter { week.contains($0) }.count) of 7") }
        let lifts = LiftPlan.week(finishedLifts, splits: splitCount, now: now, weekday: weekday, calendar: calendar)
        parts.append(lifts.target > 0 ? "lifts \(lifts.sessions) of \(lifts.target)" : "lifts \(lifts.sessions)")
        return parts.joined(separator: " · ")
    }
}
