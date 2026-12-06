import Foundation

/// When to be in bed tonight: tomorrow's sleep need before your usual wake time, plus your usual
/// time awake in the night. Pure.
struct BedtimePlan: Equatable {
    /// Shown on Today from this hour until the bedtime.
    static let fromHour = 18
    static let nights = 14
    /// A reminder this long before.
    static let reminderLead: TimeInterval = 30 * 60

    let inBed: Date
    let wake: Date
    let need: SleepScore.Need
    /// s awake in a usual night, between going to sleep and waking.
    let awake: TimeInterval

    var reminder: Date { inBed.addingTimeInterval(-Self.reminderLead) }

    /// Nil with fewer than `SleepScore.minimumConsistencyNights` Watch nights in the last `nights`.
    static func tonight(_ today: Day, history: ScoreHistory, profile: Profile, target: TimeInterval) -> BedtimePlan? {
        let calendar = history.calendar
        let tomorrow = today.adding(days: 1, calendar: calendar)
        let recent = history.prior(nights, before: tomorrow).compactMap(\.sleep).filter(\.fromWatch)
        guard recent.count >= SleepScore.minimumConsistencyNights else { return nil }
        // Minutes after midnight, so a wake at 06:50 is 410 whichever night it ended.
        let wakes = recent.map { night -> Double in
            let parts = calendar.dateComponents([.hour, .minute], from: night.end)
            return Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        }
        let awakes = recent.map { max(0, $0.end.timeIntervalSince($0.start) - $0.asleepSeconds) }
        guard let wakeMinutes = Statistics.median(wakes), let awake = Statistics.median(awakes) else { return nil }
        let need = SleepScore.need(tomorrow, history: history, profile: profile, target: target)
        let wake = tomorrow.start(calendar: calendar).addingTimeInterval(wakeMinutes.rounded() * 60)
        return BedtimePlan(inBed: wake.addingTimeInterval(-need.need - awake), wake: wake, need: need, awake: awake)
    }

    /// Whether Today shows it at `now`: from `fromHour` until the bedtime.
    func isShown(at now: Date, calendar: Calendar) -> Bool {
        calendar.component(.hour, from: now) >= Self.fromHour && now < inBed
    }
}
