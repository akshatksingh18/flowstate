import Foundation

/// One suggested action. A date in the past never starts a session or logs something for today.
enum DayFocus: Equatable {
    case resume, connect, lift, bedtime, workouts, rest, meal, food, journal

    static func choose(_ day: TodayModel, live: Bool, setup: Bool, resting: Bool, usual: Bool) -> DayFocus {
        guard day.isToday else { return .journal }
        if live { return .resume }
        if setup { return .connect }
        if day.bedtime != nil { return .bedtime }
        if !day.done.isEmpty { return .workouts }
        if resting { return .rest }
        if day.prioritizesLift(resting: false) { return .lift }
        if usual { return .meal }
        return .food
    }

    static func preferred(_ suggestion: DayFocus, preference: Preferences.Focus?, model: TodayModel, resting: Bool) -> DayFocus {
        guard model.isToday, !resting, suggestion != .connect, suggestion != .resume else { return suggestion }
        if preference == .food && suggestion != .bedtime { return suggestion == .meal ? .meal : .food }
        if preference == .train, model.next != nil, model.liftDue, model.done.isEmpty, model.plan?.band != .red {
            return .lift
        }
        return suggestion
    }

    func button(split: String?, usual: String?, liveSymbol: String?) -> (title: String, symbol: String) {
        switch self {
        case .resume: ("Resume session", liveSymbol ?? "play.fill")
        case .connect: ("Connect Apple Health", "heart")
        case .lift: ("Start " + (split ?? "session"), "dumbbell.fill")
        case .bedtime: ("Plan tonight’s sleep", "moon.stars.fill")
        case .workouts: ("Review training", "figure.run")
        case .rest: ("Manage rest", "bed.double")
        case .meal: ("Log " + (usual?.lowercased() ?? "food"), "fork.knife")
        case .food: ("Log food", "plus")
        case .journal: ("View journal", "book")
        }
    }

    static func greeting(hour: Int) -> String {
        hour < 12 ? "Good morning" : hour < 17 ? "Good afternoon" : "Good evening"
    }

    /// Previous seven calendar nights, excluding tonight and nights with no record.
    static func comparison(asleep: TimeInterval?, earlier: [TimeInterval]) -> String? {
        guard let asleep, earlier.count >= 3, let mean = Statistics.mean(earlier) else { return nil }
        let change = asleep - mean
        if abs(change) < 60 { return "Your sleep matched your \(earlier.count)-night average." }
        let direction = change > 0 ? "more" : "less"
        return "You slept \(Format.duration(abs(change))) \(direction) than your \(earlier.count)-night average."
    }
}
