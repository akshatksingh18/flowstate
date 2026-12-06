import Foundation

/// The Fitness page in words: cardio fitness, heart-rate recovery and walking heart rate, each a headline on its trend,
/// a line on the latest reading and the year's readings for the chart. Pure.
struct FitnessModel: Equatable {
    struct Card: Equatable {
        let title: String
        let headline: String
        let detail: String
        /// The last year, oldest first.
        let points: [FitnessPoint]
        let unit: String
        /// Decimals in a reading.
        var digits = 0
        /// The middle half of people your age and sex, drawn as a band; cardio fitness only.
        var reference: Fitness.Reference? = nil
    }

    let vo2Max: Card
    let recovery: Card
    let walking: Card

    /// A short line for the Workouts page; nil before any reading.
    var summary: String? {
        vo2Max.points.isEmpty && recovery.points.isEmpty ? nil : vo2Max.points.isEmpty ? recovery.headline : vo2Max.headline
    }

    static func make(_ readings: FitnessReader.Readings, now: Date, profile: Profile = Profile(), calendar: Calendar = .current, locale: Locale = .current) -> FitnessModel {
        let year = now.addingTimeInterval(-365 * 86_400)
        func number(_ value: Double, digits: Int = 0) -> String { Format.number(value, digits: digits, locale: locale) }
        func date(_ point: FitnessPoint) -> String { Format.shortDate(Day(point.date, calendar: calendar), calendar: calendar, locale: locale) }
        let months = "\(Fitness.trendDays / 30) months"

        let vo2 = readings.vo2Max.filter { $0.date >= year }
        let vo2Card: Card
        if let latest = vo2.last {
            let headline: String
            if let change = Fitness.change(vo2, now: now) {
                headline = abs(change) < Fitness.steadyVO2 ? "Cardio fitness steady over \(months)"
                    : "Cardio fitness \(change > 0 ? "up" : "down") \(number(abs(change), digits: 1)) over \(months)"
            } else {
                headline = "Cardio fitness \(number(latest.value, digits: 1))"
            }
            let reference = Fitness.reference(age: profile.age(on: Day(now, calendar: calendar)), sex: profile.sex)
            let against = reference.map { " The band is the middle half of \($0.group)'s measured treadmill tests (FRIEND registry); Apple's estimate can read about 6 low, so read it as a range." } ?? ""
            vo2Card = Card(title: "Cardio fitness", headline: headline,
                           detail: "Apple's estimate, \(number(latest.value, digits: 1)) mL/kg/min on \(date(latest)). Its level can read low; how it moves is what counts." + against,
                           points: vo2, unit: "mL/kg/min", digits: 1, reference: reference)
        } else {
            vo2Card = Card(title: "Cardio fitness", headline: "No cardio fitness yet",
                           detail: "The Watch estimates it on outdoor walks, runs and hikes of 20 minutes or more.", points: [], unit: "mL/kg/min")
        }

        let fall = readings.recovery.filter { $0.date >= year }
        let recoveryCard: Card
        if let latest = fall.last {
            var parts: [String] = []
            if let usual = Fitness.usual(fall, now: now) { parts.append("usual \(number(usual)) bpm over \(months)") }
            if let change = Fitness.change(fall, now: now) {
                parts.append(abs(change) < Fitness.steadyRecovery ? "steady" : "\(change > 0 ? "faster" : "slower") by \(number(abs(change))) bpm")
            }
            if latest.value <= Fitness.slowRecovery { parts.append("\(number(Fitness.slowRecovery)) or less is slow; one easy workout can read low") }
            recoveryCard = Card(title: "Heart-rate recovery",
                                headline: "Falls \(number(latest.value)) bpm in the minute after a workout",
                                detail: "\(date(latest))\(parts.isEmpty ? "" : " · " + parts.joined(separator: " · ")).",
                                points: fall, unit: "bpm")
        } else {
            recoveryCard = Card(title: "Heart-rate recovery", headline: "No heart-rate recovery yet",
                                detail: "The Watch measures it after a workout that raised your heart rate enough.", points: [], unit: "bpm")
        }
        let walking = readings.walking.filter { $0.date >= year }
        let walkingCard: Card
        if let latest = walking.last {
            let headline: String
            if let change = Fitness.change(walking, now: now) {
                headline = abs(change) < Fitness.steadyWalking ? "Walking heart rate steady over \(months)"
                    : "Walking heart rate \(change > 0 ? "up" : "down") \(number(abs(change))) bpm over \(months)"
            } else {
                headline = "Walking heart rate \(number(latest.value)) bpm"
            }
            walkingCard = Card(title: "Walking heart rate", headline: headline,
                               detail: "Apple's average while you walk, \(number(latest.value)) bpm on \(date(latest)). Lower at the same pace usually reads fitter; heat, illness and a brisker walk raise it.",
                               points: walking, unit: "bpm")
        } else {
            walkingCard = Card(title: "Walking heart rate", headline: "No walking heart rate yet",
                               detail: "The Watch records it on days you walk with it on.", points: [], unit: "bpm")
        }
        return FitnessModel(vo2Max: vo2Card, recovery: recoveryCard, walking: walkingCard)
    }
}
