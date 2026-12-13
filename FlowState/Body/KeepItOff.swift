import Foundation

/// The months after a cut: today's 7-day mean against the one the cut ended on, in the zones of a
/// 314-person maintenance trial (Wing 2006): under 1.4 kg (3 lb) up is holding, from 1.4 kg a word,
/// from 2.3 kg (5 lb) the point where that trial acted. Weighing support alone has not always
/// helped, so the words promise nothing.
enum KeepItOff {
    /// kg above where the cut ended.
    static let word = 1.4
    static let act = 2.3

    enum Zone: Equatable { case holding, word, act }

    struct State: Equatable {
        /// The 7-day mean the cut ended on, in kg.
        let ended: Double
        /// Today's 7-day mean minus `ended`, in kg.
        let gain: Double

        var zone: Zone { gain >= KeepItOff.act ? .act : gain >= KeepItOff.word ? .word : .holding }
    }

    /// Nil unless today's phase is maintaining straight after a cut, with a 7-day mean at both ends.
    static func state(phases: [GoalPhase], readings: [WeightReading], today: Day, calendar: Calendar = .current) -> State? {
        guard let current = BodyProgress.phase(on: today, in: phases), current.phase == .maintain else { return nil }
        let lastDay = current.startDay.adding(days: -1, calendar: calendar)
        guard BodyProgress.phase(on: lastDay, in: phases)?.phase == .cut,
              let ended = BodyProgress.sevenDayMean(readings, endingOn: lastDay, calendar: calendar)?.kilograms,
              let now = BodyProgress.sevenDayMean(readings, endingOn: today, calendar: calendar)?.kilograms else { return nil }
        return State(ended: ended, gain: now - ended)
    }
}
