import Foundation

/// One heart notification Apple Watch sent, as Apple Health keeps it: high or low heart rate (with
/// the bpm the person chose in the Watch app) or an irregular rhythm. Read only: Health lets no app
/// write them, and no score, tag or baseline reads them. Pure.
struct HeartAlert: Equatable, Codable {
    enum Kind: String, Codable, CaseIterable {
        case high, low, irregular
    }

    let kind: Kind
    /// When the sample starts in Health.
    let time: Date
    /// bpm, the person's setting for a high or low alert; nil for irregular rhythm, which has none.
    let threshold: Double?

    /// The alerts that belong to a day: those inside its main sleep (the night that ended that
    /// morning, Recovery's night), and those on its calendar day outside any sleep that ends on a
    /// later day (an alert after falling asleep at 23:00 belongs to the next morning). Oldest first.
    static func belonging(_ alerts: [HeartAlert], night: DateInterval?, day: DateInterval, laterSleeps: [DateInterval]) -> [HeartAlert] {
        alerts.filter { alert in
            if night?.contains(alert.time) == true { return true }
            return day.contains(alert.time) && !laterSleeps.contains { $0.contains(alert.time) }
        }
        .sorted { $0.time < $1.time }
    }
}
