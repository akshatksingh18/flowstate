import Foundation
import SwiftData

/// Akshat's display and planning preferences, one stored value. Every field is optional so a
/// preference added later has a default and old rows still decode; the defaults live here.
struct Preferences: StoredValue {
    static let kind = "preferences"
    /// The one row's ID, so saving always replaces it.
    static let singletonID = UUID(uuidString: "6F6C1E0A-0000-4000-8000-000000000001") ?? UUID()

    enum Focus: String, Codable, CaseIterable {
        case auto = "Auto", sleep = "Sleep", train = "Train", food = "Food"
    }

    enum BodyStart: String, Codable, CaseIterable {
        case weight = "Weight", strength = "Strength", measures = "Measures", photos = "Photos"
    }
    enum SingleTask: String, Codable, CaseIterable {
        case meal = "Log a meal", walk = "Take a walk", journal = "Open journal"
    }
    var bodyStart: BodyStart?
    var firstTask: SingleTask?
    var singleTaskDate: Day?
    var singleTaskDone: Bool?
    var openingFocus: Focus?

    func singleTask(on day: Day) -> SingleTask? {
        singleTaskDate == day ? firstTask : nil
    }

    mutating func simplify(_ task: SingleTask?, on day: Day) {
        firstTask = task
        singleTaskDate = task == nil ? nil : day
        singleTaskDone = nil
    }

    var initialBodyView: BodyStart {
        quiet && (bodyStart == nil || bodyStart == .weight || bodyStart == .photos) ? .strength : bodyStart ?? .weight
    }
    var quietMode: Bool?
    /// An independent, untimed choice. Leave the user's Quiet schedule intact.
    var gentleMode: Bool?
    enum DayStyle: String, Codable, CaseIterable {
        case normal = "Normal", busy = "Busy", travel = "Travel", rest = "Rest", gentle = "Gentle"
    }
    var dayStyles: [String: DayStyle]?
    var partialDays: Set<Day>?
    var dismissedReviewWeek: Day?

    func style(on day: Day) -> DayStyle {
        if gentleMode == true { return .gentle }
        if dayStyles?[day.key] == .gentle { return .gentle }
        if let since = restingSince, since <= day { return .rest }
        return dayStyles?[day.key] ?? .normal
    }

    var gentle: Bool { style(on: Day(.now)) == .gentle }
    func partial(_ day: Day) -> Bool { partialDays?.contains(day) == true }

    mutating func setPartial(_ marked: Bool, day: Day) {
        var days = partialDays ?? []
        if marked { days.insert(day) } else { days.remove(day) }
        partialDays = days.isEmpty ? nil : days
    }

    mutating func setGentle(_ enabled: Bool, on day: Day) {
        if enabled || style(on: day) == .gentle { setPartial(true, day: day) }
        gentleMode = enabled ? true : nil
        if dayStyles?[day.key] == .gentle { dayStyles?[day.key] = nil }
    }

    mutating func choose(_ style: DayStyle, on day: Day) {
        if gentleMode == true || dayStyles?[day.key] == .gentle { setGentle(false, on: day) }
        if style == .gentle { setPartial(true, day: day) }
        if style != .rest && style != .gentle && restingSince != nil { setResting(false, today: day) }
        var styles = dayStyles ?? [:]
        styles[day.key] = style == .normal ? nil : style
        dayStyles = styles.isEmpty ? nil : styles
    }
    var skippedSetup: Bool?
    /// The plates owned and the steps dumbbells and machines come in, by weight unit (`LiftGear`).
    var plateSizes: [String: [Double]]?
    var dumbbellSteps: [String: Double]?
    var machineSteps: [String: Double]?
    var weekOverride: Day?
    var weekLiftDays: [Int]?
    var weekRunDays: [Int]?
    var sessionDay: Day?
    var sessionSplit: UUID?
    var sessionMinutes: Int?
    var sessionDumbbells: Bool?
    var observationTag: String?
    var observationStart: Day?
    var hideObservation: Bool?
    var quietUntil: Day?
    var quiet: Bool { isQuiet(on: Day(.now)) }

    func isQuiet(on date: Day) -> Bool {
        style(on: date) == .gentle || (quietMode == true && (quietUntil.map { date < $0 } ?? true))
    }

    mutating func setQuiet(_ enabled: Bool, until day: Day? = nil) {
        quietMode = enabled
        quietUntil = enabled ? day : nil
    }

    enum BankSpread: String, Codable {
        /// The bank shared evenly over the days left.
        case even
        /// The whole bank available on any day.
        case whole
    }

    /// The unit tape measurements are typed and shown in; they are stored in inches either way.
    enum LengthUnit: String, Codable, CaseIterable {
        case inch = "in"
        case cm

        static let centimetresPerInch = 2.54

        func value(fromInches inches: Double) -> Double { self == .inch ? inches : inches * Self.centimetresPerInch }
        func inches(_ value: Double) -> Double { self == .inch ? value : value / Self.centimetresPerInch }
    }

    var id: UUID = Preferences.singletonID
    /// The week's first day, 1 Sunday ... 7 Saturday.
    var weekStart: Int?
    var bankSpread: BankSpread?
    /// The day the whole calorie bank goes to, chosen on Food's Calorie bank card; other days share it.
    var bankAllOn: Day?
    var sleepTargetMinutes: Int?
    /// Whether logged food and weigh-ins are written to Apple Health; nil means yes.
    var writeFoodToHealth: Bool?
    var writeWeightToHealth: Bool?
    /// The raw value of the mass unit weights are shown in; nil shows each in the unit it was weighed in.
    var weightUnit: String?
    var lengthUnit: LengthUnit?
    var distanceUnit: DistanceUnit?
    var energyUnit: EnergyUnit?
    /// The first day of the week whose goal check-in was answered.
    var checkInWeek: Day?
    /// The first day Today's way-back card may show again after "Not now".
    var wayBackHiddenUntil: Day?
    /// Rest mode (rest or sick days): on since this day, nil when off.
    var restingSince: Day?
    /// Days of rest mode before it was last turned off, so streaks stay paused over them.
    var restDays: [Day]?
    /// Reminders that log: the usual meal at its time, and the morning's weight; off unless set.
    var mealReminders: Bool?
    var weightReminder: Bool?
    /// The morning note when last night was off; off unless set.
    var morningNote: Bool?
    /// Tags you added to the Last night card, after Alcohol, Travel and Stress.
    var ownTags: [String]?
    /// The week plan's lift and run weekdays (1 Sunday ... 7 Saturday), a run's minutes, and runs on a treadmill.
    var liftDays: [Int]?
    var runDays: [Int]?
    var runMinutes: Int?
    var runIndoor: Bool?

    var date: Date { .distantPast }

    /// Monday unless set.
    var weekday: Int { weekStart.flatMap { (1...7).contains($0) ? $0 : nil } ?? 2 }
    var spread: BankSpread { bankSpread ?? .even }
    var writesFood: Bool { writeFoodToHealth ?? true }
    var writesWeight: Bool { writeWeightToHealth ?? true }
    var length: LengthUnit { lengthUnit ?? .inch }
    var isResting: Bool { restingSince != nil || dayStyles?[Day(.now).key] == .rest }
    var remindsMeals: Bool { mealReminders ?? false }
    var remindsWeight: Bool { weightReminder ?? false }
    var sendsMorningNote: Bool { morningNote ?? false }

    /// Rest mode's days up to `today`: those kept from before and each one since it was turned on.
    func rest(through today: Day, calendar: Calendar = .current) -> Set<Day> {
        var days = Set(restDays ?? [])
        for (key, style) in dayStyles ?? [:] where style == .rest {
            if let day = Day(key: key), day <= today { days.insert(day) }
        }
        if var day = restingSince {
            while day <= today {
                days.insert(day)
                day = day.adding(days: 1, calendar: calendar)
            }
        }
        return days
    }

    /// Turns rest mode on from `today`, or off, keeping its days (the last year of them).
    mutating func setResting(_ on: Bool, today: Day, calendar: Calendar = .current) {
        if dayStyles?[today.key] == .rest { dayStyles?[today.key] = nil }
        if on {
            if restingSince == nil { restingSince = today }
            return
        }
        let yearAgo = today.adding(days: -365, calendar: calendar)
        restDays = rest(through: today, calendar: calendar).filter { $0 >= yearAgo }.sorted()
        restingSince = nil
    }

    /// Seconds; eight hours unless set.
    var sleepTarget: TimeInterval {
        sleepTargetMinutes.flatMap { $0 > 0 ? TimeInterval($0) * 60 : nil } ?? SleepScore.defaultTarget
    }

    /// The saved preferences, or the defaults when none are saved.
    @MainActor
    static func load(_ context: ModelContext) throws -> Preferences {
        try RecordStore<Preferences>(context: context).value(singletonID) ?? Preferences()
    }

    @MainActor
    func save(_ context: ModelContext) throws {
        var value = self
        value.id = Self.singletonID
        try RecordStore<Preferences>(context: context).save(value)
    }
}
