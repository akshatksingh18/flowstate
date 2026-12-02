import Foundation

/// Once a week, the food goal the body goal's rate asks for: the learned calories burned plus the
/// energy of the planned weekly change. It only suggests; the goal changes when Akshat taps. nil
/// once the week is answered, outside a body goal or before its third week, without a learned
/// number or a food goal, and when the step it may take can't move toward what the rate asks.
/// Rules: scores.md.
struct GoalCheckIn: Equatable {
    /// kcal; the largest change one check-in suggests.
    static let largestStep = 400.0
    /// kcal; it never suggests a goal under this.
    static let lowest = 1_500.0
    /// kcal; a goal this close to what the rate asks is on track.
    static let onTrackMargin = 100.0
    /// A body goal this young still shows the weight from before it.
    static let settlingDays = 14

    /// The first day of the week it is for.
    let week: Day
    let phase: GoalPhase.Phase
    /// The body goal's kg per week: negative for a cut, 0 when maintaining.
    let rate: Double
    /// The food goal now, kcal.
    let goal: Double
    /// What the rate asks for, kcal.
    let wanted: Double
    /// The calories burned it learned, kcal.
    let burned: Double
    /// The new goal, kcal; nil when on track.
    let suggested: Double?
    /// The weight trend in kg per week, when there is one.
    let actual: Double?

    var isOnTrack: Bool { suggested == nil }
    /// Whether the suggestion stops short of what the rate asks, held back by the step or the floor.
    var isPartial: Bool { suggested.map { abs($0 - wanted) >= Self.onTrackMargin } ?? false }

    static func find(today: Day, weekday: Int, phase: GoalPhase?, learned: LearnedMaintenance?, goal: Double?,
                     trend: BodyProgress.Trend?, answered: Day?, calendar: Calendar = .current) -> GoalCheckIn? {
        let week = today.weekStart(weekday: weekday, calendar: calendar)
        guard answered != week, let phase, let learned, let goal, goal > 0,
              phase.endDay.map({ today <= $0 }) ?? true,
              phase.startDay.adding(days: settlingDays, calendar: calendar) <= today
        else { return nil }
        let rate: Double
        switch phase.phase {
        case .maintain: rate = 0
        case .cut, .bulk:
            guard let planned = phase.ratePerWeek, planned != 0 else { return nil }
            rate = planned
        }
        let wanted = learned.daily + rate * BodyProgress.kcalPerKilogram / 7
        func checkIn(_ suggested: Double?) -> GoalCheckIn {
            GoalCheckIn(week: week, phase: phase.phase, rate: rate, goal: goal, wanted: wanted, burned: learned.daily,
                        suggested: suggested, actual: trend?.perWeek)
        }
        if abs(wanted - goal) < onTrackMargin { return checkIn(nil) }
        let step = min(max(wanted - goal, -largestStep), largestStep)
        let suggested = max(lowest, ((goal + step) / 10).rounded() * 10)
        // Silent when the floor or the rounding leaves no move toward what the rate asks.
        guard (suggested - goal) * (wanted - goal) > 0 else { return nil }
        return checkIn(suggested)
    }
}
