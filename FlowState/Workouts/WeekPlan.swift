import Foundation

/// The week's planned lift and run days, set in Settings, and what Today says of them. A planned
/// day that passed undone carries to the next free day of the same week, without comment. Pure.
struct WeekPlan: Equatable {
    static let defaultRunMinutes = 30
    static let runRange = 10...120

    enum Kind: Equatable { case lift, run }

    /// Today's place in the plan for one kind.
    struct Status: Equatable {
        let kind: Kind
        let done: Int
        let target: Int
        /// Today's own session is done.
        let doneToday: Bool
        /// Today holds a day that passed undone earlier in the week.
        let carried: Bool
    }

    /// Calendar weekdays, 1 Sunday ... 7 Saturday.
    var liftDays: Set<Int> = []
    var runDays: Set<Int> = []
    /// A planned run's length.
    var runMinutes = defaultRunMinutes
    var runIndoor = false

    var isEmpty: Bool { liftDays.isEmpty && runDays.isEmpty }

    /// From the stored preferences, dropping weekdays out of range and clamping the length.
    init(liftDays: [Int]? = nil, runDays: [Int]? = nil, runMinutes: Int? = nil, runIndoor: Bool? = nil) {
        self.liftDays = Set((liftDays ?? []).filter { (1...7).contains($0) })
        self.runDays = Set((runDays ?? []).filter { (1...7).contains($0) })
        self.runMinutes = min(max(runMinutes ?? Self.defaultRunMinutes, Self.runRange.lowerBound), Self.runRange.upperBound)
        self.runIndoor = runIndoor ?? false
    }

    static func runFirst(due: Bool, carried: Bool, liftDue: Bool) -> Bool {
        due && (!carried || !liftDue)
    }

    var conflicts: Set<Int> { liftDays.intersection(runDays) }

    /// Work on a copy so dismissing the editor has no side effects.
    func movingLift(from source: Int?, to destination: Int) -> WeekPlan {
        guard (1...7).contains(destination), !liftDays.contains(destination) else { return self }
        var copy = self
        if let source { copy.liftDays.remove(source) }
        copy.liftDays.insert(destination)
        return copy
    }

    func activity(on weekday: Int) -> String {
        switch (liftDays.contains(weekday), runDays.contains(weekday)) {
        case (true, true): "Lift + run"
        case (true, false): "Lift"
        case (false, true): "Run"
        case (false, false): "Free"
        }
    }

    func days(_ kind: Kind) -> Set<Int> { kind == .lift ? liftDays : runDays }

    /// Today for one kind: nil without planned days, once the week's planned count is done, or on a
    /// day neither planned nor needed to catch up. `done` counts this week's sessions, today's included.
    func status(_ kind: Kind, done: Int, doneToday: Bool, today: Day, weekday: Int, calendar: Calendar = .current) -> Status? {
        let planned = days(kind)
        guard !planned.isEmpty else { return nil }
        let target = planned.count
        let isPlanned = planned.contains(Self.weekday(today, calendar: calendar))
        if doneToday { return Status(kind: kind, done: done, target: target, doneToday: true, carried: false) }
        guard done < target else { return nil }
        if isPlanned { return Status(kind: kind, done: done, target: target, doneToday: false, carried: false) }
        let start = today.weekStart(weekday: weekday, calendar: calendar)
        let rest = (0..<7).map { start.adding(days: $0, calendar: calendar) }.filter { $0 >= today }
        let left = rest.filter { planned.contains(Self.weekday($0, calendar: calendar)) }.count
        guard done + left < target else { return nil }
        return Status(kind: kind, done: done, target: target, doneToday: false, carried: true)
    }

    /// "Lift day: Push A · 1 of 3 done this week", "Run day, carried over: 30 min · 0 of 2 done this week",
    /// "Run done · 2 of 2 this week".
    func line(_ status: Status, liftName: String? = nil) -> String {
        let name = status.kind == .lift ? "Lift" : "Run"
        if status.doneToday { return "\(name) done · \(status.done) of \(status.target) this week" }
        let what: String? = status.kind == .lift ? liftName : "\(runMinutes) min\(runIndoor ? " on the treadmill" : "")"
        let head = status.carried ? "\(name) day, carried over" : "\(name) day"
        let count = "\(status.done) of \(status.target) done this week"
        return [what.map { "\(head): \($0)" } ?? head, count].joined(separator: " · ")
    }

    /// "Lifts Mon, Wed, Fri · runs Tue, Sat, 30 min"; "Nothing planned" when empty.
    func summary(weekday: Int, calendar: Calendar = .current, locale: Locale = .current) -> String {
        guard !isEmpty else { return "Nothing planned" }
        let names = { (days: Set<Int>) in Self.ordered(days, weekday: weekday).map { Self.shortName($0, calendar: calendar, locale: locale) }.joined(separator: ", ") }
        var parts: [String] = []
        if !liftDays.isEmpty { parts.append("Lifts \(names(liftDays))") }
        if !runDays.isEmpty { parts.append("\(parts.isEmpty ? "Runs" : "runs") \(names(runDays)), \(runMinutes) min") }
        return parts.joined(separator: " · ")
    }

    /// The days from `from` for `count` days that are run days, at most `limit`, oldest first.
    func runDates(from: Day, count: Int, limit: Int, calendar: Calendar = .current) -> [Day] {
        (0..<max(0, count)).map { from.adding(days: $0, calendar: calendar) }
            .filter { runDays.contains(Self.weekday($0, calendar: calendar)) }
            .prefix(max(0, limit)).map { $0 }
    }

    /// Weekdays in the order the week runs from `weekday`.
    static func ordered(_ days: Set<Int>, weekday: Int) -> [Int] {
        days.sorted { ($0 - weekday + 7) % 7 < ($1 - weekday + 7) % 7 }
    }

    static func weekday(_ day: Day, calendar: Calendar = .current) -> Int {
        calendar.component(.weekday, from: day.start(calendar: calendar))
    }

    static func shortName(_ weekday: Int, calendar: Calendar = .current, locale: Locale = .current) -> String {
        var calendar = calendar
        calendar.locale = locale
        let symbols = calendar.shortWeekdaySymbols
        return symbols.indices.contains(weekday - 1) ? symbols[weekday - 1] : "?"
    }
}

extension Preferences {
    func schedule(on day: Day, calendar: Calendar = .current) -> WeekPlan {
        let edited = weekOverride == day.weekStart(weekday: weekday, calendar: calendar)
        return WeekPlan(liftDays: edited ? weekLiftDays ?? liftDays : liftDays,
                        runDays: edited ? weekRunDays ?? runDays : runDays,
                        runMinutes: runMinutes, runIndoor: runIndoor)
    }

    mutating func setWeek(_ plan: WeekPlan, on day: Day, calendar: Calendar = .current) {
        weekOverride = day.weekStart(weekday: weekday, calendar: calendar)
        weekLiftDays = plan.liftDays.sorted()
        weekRunDays = plan.runDays.sorted()
    }
}
