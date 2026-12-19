import Foundation

/// The weekly calorie bank: the week's budget is the sum of each day's goal; each finished day
/// with food logged banks its goal minus what was eaten, and the days left share the bank (or today
/// takes it all), never below BMR, or below the goal when the goal is already under BMR. A finished day with nothing logged neither banks nor spends, and the bank never
/// moves the daily goal. Rules: features.md, Added from the mockups.
struct CalorieBank: Equatable {
    enum Spread {
        /// The bank shared evenly over the days left, today included.
        case even
        /// The whole bank available today.
        case whole
    }

    struct DayLine: Equatable {
        let day: Day
        let goal: Double
        /// kcal; nil when nothing was logged.
        let eaten: Double?
        let isToday: Bool
        /// The day's maintenance estimate, for the gap; nil when it waits on its inputs.
        let maintenance: Double?
    }

    let weekStart: Day
    /// The week's days up to today, each with a goal in force.
    let days: [DayLine]
    /// The sum of the goals of the days with one, the days after today included.
    let budget: Double
    let eaten: Double
    /// Goal minus eaten over the finished days with food logged.
    let banked: Double
    /// Today and the days after it.
    let daysLeft: Int
    /// Today's goal plus its share of the bank; a bank that's over never takes it below BMR, or below
    /// the goal when the goal is already under BMR, and a goal under BMR is never raised to it.
    let todayAllowance: Double
    /// What the week has left: the goals still to come plus the bank, minus today's food.
    let weekLeft: Double
    /// Eaten minus the maintenance estimate over the finished logged days that have both.
    let maintenanceGap: Double?

    /// Future rows assume the adjusted allowance is used each day. For savings only.
    func allocation(on day: Day, goal: Double, allToday: Bool) -> Double {
        guard let current = today, day >= current.day, banked > 0 else { return goal }
        return goal + (allToday ? (day == current.day ? banked : 0) : banked / Double(daysLeft))
    }

    var finished: [DayLine] { days.filter { !$0.isToday && $0.eaten != nil } }
    var today: DayLine? { days.first(where: \.isToday) }
    /// The gap as kg, by the 3,500 kcal per lb rule: rough, and it overstates the deficit a lean
    /// person needs (Hall 2008), so the kg it gives is labelled as an estimate.
    var gapKilograms: Double? { maintenanceGap.map { $0 / BodyProgress.kcalPerKilogram } }

    /// nil without a goal today.
    static func make(
        today: Day, weekday: Int, goal: (Day) -> Double?, eaten: [Day: Double], maintenance: [Day: Double],
        bmr: Double?, spread: Spread, calendar: Calendar = .current
    ) -> CalorieBank? {
        guard let todayGoal = goal(today) else { return nil }
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let week = (0..<7).map { start.adding(days: $0, calendar: calendar) }
        let lines = week.filter { $0 <= today }.compactMap { day in
            goal(day).map { DayLine(day: day, goal: $0, eaten: eaten[day], isToday: day == today, maintenance: maintenance[day]) }
        }
        let later = week.filter { $0 > today }.compactMap(goal)
        let finished = lines.filter { !$0.isToday }
        let banked = finished.reduce(0) { total, line in line.eaten.map { total + line.goal - $0 } ?? total }
        let daysLeft = later.count + 1
        let share = spread == .even ? banked / Double(daysLeft) : banked
        let eatenToday = eaten[today] ?? 0
        let gaps = finished.compactMap { line in line.eaten.flatMap { eaten in line.maintenance.map { eaten - $0 } } }
        return CalorieBank(
            weekStart: start,
            days: lines,
            budget: lines.reduce(0) { $0 + $1.goal } + later.reduce(0, +),
            eaten: lines.compactMap(\.eaten).reduce(0, +),
            banked: banked,
            daysLeft: daysLeft,
            todayAllowance: max(min(bmr ?? 0, todayGoal), todayGoal + share),
            weekLeft: todayGoal + later.reduce(0, +) + banked - eatenToday,
            maintenanceGap: gaps.isEmpty ? nil : gaps.reduce(0, +)
        )
    }
}
