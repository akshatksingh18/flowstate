import Foundation

/// One drink of water added on Food, written to Apple Health as water while Food's write switch is
/// on. FlowState's own data: in the backup and the spreadsheet. There is no target. Pure.
struct WaterDrink: HealthWritable {
    static let kind = "water"
    static let healthFields: [HealthField] = [.water]

    let id: UUID
    let drankAt: Date
    /// ml
    let millilitres: Double
    var revision: Int
    var healthRevision: Int?

    var date: Date { drankAt }

    init(id: UUID = UUID(), drankAt: Date, millilitres: Double, revision: Int = 1, healthRevision: Int? = nil) {
        self.id = id
        self.drankAt = drankAt
        self.millilitres = millilitres
        self.revision = revision
        self.healthRevision = healthRevision
    }

    var healthSamples: [HealthSample] { [sample(.water, millilitres, at: drankAt)].compactMap { $0 } }
}

/// Water's two buttons and its day, in ml whatever the unit shown. Pure.
enum WaterAmounts {
    static let millilitresPerFluidOunce = 29.573_5

    /// The two buttons: 250 and 500 ml with km, 8 and 16 fl oz with mi.
    static func buttons(_ distance: Preferences.DistanceUnit) -> [Double] {
        distance == .km ? [250, 500] : [8, 16].map { $0 * millilitresPerFluidOunce }
    }

    /// When a drink added on `day` at `now` counts: `now` when it falls on that day, else the day's noon,
    /// as food logged on another day.
    static func time(on day: Day, now: Date, calendar: Calendar = .current) -> Date {
        let start = day.start(calendar: calendar)
        let end = day.adding(days: 1, calendar: calendar).start(calendar: calendar)
        return now >= start && now < end ? now : start.addingTimeInterval(12 * 3_600)
    }
}

/// A day's drinks, oldest first, and their total with water other apps logged in Health. Pure.
struct WaterDay: Equatable {
    let drinks: [WaterDrink]
    /// ml other apps logged; nil when none or not readable.
    var others: Double? = nil

    /// ml
    var total: Double { drinks.reduce(0) { $0 + $1.millilitres } + (others ?? 0) }
    var last: Date? { drinks.last?.drankAt }
}
