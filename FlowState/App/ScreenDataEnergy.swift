import Foundation
import SwiftData

/// Calories burned (Energy v2) and the treadmill log, for the Food, Today, Body and Train pages.
extension ScreenData {
    /// What each day's calories burned are built from, read once.
    struct EnergyBook {
        let readings: [WeightReading]
        let inputs: [Day: DailyInputs]
        let profile: Profile
        /// Every lift session, the active one included.
        let lifts: [LiftWorkout]
        let muscles: MuscleBook
        let treadmill: [TreadmillSession]
        let sleepTarget: TimeInterval
        let calendar: Calendar

        /// The person behind the day's rates, with the 7-day mean weight it used.
        func person(_ day: Day) -> (ScoreOutcome<Energy.Person>, Double?) {
            let kilograms = BodyProgress.sevenDayMean(readings, endingOn: day, calendar: calendar)?.kilograms
            return (Energy.person(day, kilograms: kilograms, profile: profile), kilograms)
        }

        /// The logged treadmill and lift sessions touching `day`.
        func sessions(_ day: Day, person: Energy.Person, now: Date) -> [Energy.Session] {
            let window = DateInterval(start: day.start(calendar: calendar), end: day.adding(days: 1, calendar: calendar).start(calendar: calendar))
            let walks = treadmill.filter { window.intersects(DateInterval(start: $0.startedAt, end: max($0.startedAt, $0.endedAt ?? now))) }
                .compactMap { Treadmill.energy($0, kilograms: person.kilograms, now: now) }
            let lifted = lifts.filter { window.intersects(DateInterval(start: $0.startedAt, end: max($0.startedAt, $0.endedAt ?? now))) }
                .compactMap { workout in LiftEnergy.estimate(workout, book: muscles, person: person, now: now)?
                    .session(id: workout.id, title: workout.splitName ?? "Lift session") }
            return walks + lifted
        }

        /// The day up to `now`, matched by `offset`, with the weight it used.
        func energy(_ day: Day, entries: [FoodEntry], now: Date = .now, offset: Double?) -> (ScoreOutcome<Energy>, Double?) {
            let (outcome, kilograms) = self.person(day)
            let person: Energy.Person
            switch outcome {
            case .ready(let ready): person = ready
            case .waiting(let waiting): return (.waiting(waiting), kilograms)
            }
            let finished = now >= day.adding(days: 1, calendar: calendar).start(calendar: calendar)
            let next = inputs[day.adding(days: 1, calendar: calendar)]?.sleep
            let nights = Energy.nights(day, ending: inputs[day]?.sleep, next: next, finished: finished, target: sleepTarget, calendar: calendar)
            let recent = (1...14).compactMap { inputs[day.adding(days: -$0, calendar: calendar)]?.sleep }
            let digestion = entries.compactMap(\.nutrients.digestionEnergy).reduce(0, +)
            return (.ready(Energy.day(
                day, now: now, person: person, inputs: inputs[day], sleep: nights.windows, sleepAssumed: nights.assumed,
                sessions: sessions(day, person: person, now: now), digestion: digestion, offset: offset,
                bedtime: Energy.usualBedtime(day, nights: recent, target: sleepTarget, calendar: calendar), calendar: calendar
            )), kilograms)
        }

        /// The model's whole days over the learned window before `day`, unmatched: the days whose
        /// food the learned calories counted.
        func models(before day: Day, food: [FoodEntry]) -> [Day: Double] {
            let byDay = Dictionary(grouping: food, by: \.day)
            let whole = FoodDays.whole(FoodDays.totals(food))
            var models: [Day: Double] = [:]
            for other in whole.keys where other < day {
                models[other] = energy(other, entries: byDay[other] ?? [], offset: nil).0.value?.model
            }
            return models
        }
    }

    func energyBook(_ context: ModelContext, profile: Profile, history: [DailyInputs], calendar: Calendar = .current) throws -> EnergyBook {
        let lifts = try RecordStore<LiftWorkout>(context: context).all()
        let splits = try LiftLog(context: context).splits()
        return EnergyBook(
            readings: try BodyLog(context: context).readings(),
            inputs: Dictionary(history.map { ($0.day, $0) }, uniquingKeysWith: { _, last in last }),
            profile: profile, lifts: lifts,
            muscles: MuscleBook(splits: splits, finished: lifts.filter { !$0.isActive }),
            treadmill: try TreadmillLog(context: context).all(),
            sleepTarget: preferences.sleepTarget, calendar: calendar
        )
    }

    /// A lift session's calories, once the weight and Health profile allow; nil otherwise.
    func liftEnergy(_ workout: LiftWorkout, profile: Profile, history: [DailyInputs]) -> LiftEnergy? {
        read("Calories") { context -> LiftEnergy? in
            let book = try energyBook(context, profile: profile, history: history)
            guard let person = book.person(Day(workout.startedAt)).0.value else { return nil }
            return LiftEnergy.estimate(workout, book: book.muscles, person: person)
        } ?? nil
    }

    /// The 7-day mean weight on `day`, for a treadmill session's calories.
    func kilograms(on day: Day) -> Double? {
        read("Body") { try BodyProgress.sevenDayMean(BodyLog(context: $0).readings(), endingOn: day)?.kilograms } ?? nil
    }

    // MARK: Treadmill

    /// Every treadmill session, oldest first.
    func treadmillSessions() -> [TreadmillSession] {
        read("The treadmill log") { try TreadmillLog(context: $0).all() } ?? []
    }

    @discardableResult
    func startTreadmill(_ mode: TreadmillSession.Mode = .walk) -> Bool {
        made("Starting the treadmill session") { try TreadmillLog(context: $0).start(mode: mode) } != nil
    }

    /// Applies one change to the session's current segment and saves it.
    @discardableResult
    func changeTreadmill(_ session: TreadmillSession, _ change: (inout TreadmillSession.Segment) -> Void) -> Bool {
        made("Saving the treadmill session") { context -> Void in
            var changed = try RecordStore<TreadmillSession>(context: context).value(session.id) ?? session
            changed.set(change)
            try TreadmillLog(context: context).save(changed)
        } != nil
    }

    /// Finishes the session; returns it as saved, or nil when it failed or was under a minute.
    func finishTreadmill(_ session: TreadmillSession) -> TreadmillSession? {
        made("Finishing the treadmill session") { context -> TreadmillSession? in
            let store = RecordStore<TreadmillSession>(context: context)
            try TreadmillLog(context: context).finish(try store.value(session.id) ?? session)
            return try store.value(session.id)
        } ?? nil
    }

    func deleteTreadmill(_ id: UUID) {
        _ = made("Deleting the treadmill session") { try TreadmillLog(context: $0).delete(id) }
    }
}
