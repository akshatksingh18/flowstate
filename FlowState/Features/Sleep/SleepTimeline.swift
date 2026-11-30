import Foundation

/// The night as spans on four stage lanes, with the clock times along it. Positions are 0 to 1 from
/// the sleep's start to its end.
struct SleepTimeline: Equatable {
    struct Lane: Equatable {
        /// Matches `SleepModel.Stage.name`.
        let name: String
        let stage: SleepSegment.Stage
    }

    struct Span: Equatable {
        /// Index into `lanes`.
        let lane: Int
        let from: Double
        let to: Double
    }

    struct Tick: Equatable {
        let position: Double
        let label: String
    }

    static let lanes = [Lane(name: "Awake", stage: .awake), Lane(name: "REM", stage: .rem),
                        Lane(name: "Core", stage: .core), Lane(name: "Deep", stage: .deep)]
    /// A clock label keeps this far from the start and end labels.
    static let edgeClearance = 0.16

    let spans: [Span]
    /// The start, round hours in between, then the end.
    let ticks: [Tick]

    /// nil without staged sleep; a night of unspecified sleep has nothing to place on a lane.
    static func make(_ night: SleepNight?, calendar: Calendar = .current) -> SleepTimeline? {
        guard let night, let phases = night.phases, night.end > night.start else { return nil }
        let length = night.end.timeIntervalSince(night.start)
        func position(_ date: Date) -> Double { min(1, max(0, date.timeIntervalSince(night.start) / length)) }
        let spans = phases.compactMap { phase -> Span? in
            guard let lane = lanes.firstIndex(where: { $0.stage == phase.stage }) else { return nil }
            return Span(lane: lane, from: position(phase.start), to: position(phase.end))
        }
        guard spans.contains(where: { lanes[$0.lane].stage.isAsleep }) else { return nil }

        var ticks = [Tick(position: 0, label: Format.clock(night.start, calendar: calendar))]
        let step = length > 10 * 3_600 ? 4 : 2
        var hour = calendar.nextDate(after: night.start, matching: DateComponents(minute: 0), matchingPolicy: .nextTime)
        while let date = hour, date < night.end {
            let place = position(date)
            if calendar.component(.hour, from: date).isMultiple(of: step), place >= edgeClearance, place <= 1 - edgeClearance {
                ticks.append(Tick(position: place, label: Format.clock(date, calendar: calendar)))
            }
            hour = date.addingTimeInterval(3_600)
        }
        ticks.append(Tick(position: 1, label: Format.clock(night.end, calendar: calendar)))
        return SleepTimeline(spans: spans, ticks: ticks)
    }
}
