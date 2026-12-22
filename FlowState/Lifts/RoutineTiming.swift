import Foundation

/// Elapsed time includes rest and transitions. Only comparable, full routines inform the next plan.
struct RoutineTiming: Equatable {
    let minutes: Int
    let typical: String?
    let factor: Double

    init(_ split: LiftSplit, finished: [LiftWorkout], now: Date = .now) {
        let standard = LiftPlan.minutes(split)
        let cutoff = now.addingTimeInterval(-112 * 86400)
        let recent = finished.filter { $0.splitID == split.id && $0.startedAt >= cutoff && $0.startedAt < now }
            .sorted { $0.startedAt > $1.startedAt }
        let samples = recent.compactMap { session -> Int? in
            guard let end = session.endedAt, end <= now, session.setsEach == nil,
                  session.skipped.isEmpty, session.stoppedIDs?.isEmpty != false,
                  !split.exercises.isEmpty, session.exercises.count == split.exercises.count else { return nil }
            let elapsed = end.timeIntervalSince(session.startedAt)
            guard elapsed >= 60, elapsed <= 4 * 3600 else { return nil }
            for item in split.exercises {
                guard let done = session.exercises.first(where: { $0.splitExerciseID == item.id }),
                      LiftName.key(done.name) == LiftName.key(item.name), done.insteadOf == nil,
                      done.working.count == item.sets else { return nil }
            }
            return Int((elapsed / 60).rounded(.up))
        }.prefix(8).sorted()
        guard samples.count >= 3 else {
            minutes = standard
            typical = nil
            factor = 1
            return
        }
        let middle = samples.count / 2
        let median = (samples[middle] + samples[(samples.count - 1) / 2] + 1) / 2
        let trim = samples.count / 4
        let low = samples[trim], high = samples[samples.count - 1 - trim]
        typical = low == high ? "Usually \(low) min" : "Usually \(low)–\(high) min"
        minutes = median
        factor = Double(median) / Double(standard)
    }

    var label: String { typical ?? "about \(minutes) min" }

    func budget(_ available: Int) -> Int {
        Int((Double(available) / factor).rounded(.down))
    }
}
