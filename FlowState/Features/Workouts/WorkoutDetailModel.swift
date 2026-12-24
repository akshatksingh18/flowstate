import Foundation

/// One workout's page: its stats from the stored record, and splits, zones and route from the
/// samples Health returns when the page opens.
struct WorkoutDetailModel: Equatable {
    struct Stat: Equatable {
        let value: String
        let label: String
    }

    struct Zone: Equatable {
        let number: Int
        let name: String
        let seconds: Double
        /// Of the zone with the most time, 0–1.
        let share: Double
        let time: String
    }

    let title: String
    let stats: [Stat]
    let splits: [WorkoutProgress.Split]
    /// Easiest first; empty without heart rate or anchors.
    let zones: [Zone]
    let how: HowItWorks?

    static let zoneNames = ["Easy", "Steady", "Brisk", "Hard", "All-out"]
    let route: [RoutePoint]
    /// The fastest 5 km inside this workout.
    let bestFiveKm: Double?
    /// A run well past your recent longest: what happened and what to do next; nil otherwise.
    var jump: Note? = nil

    struct Note: Equatable {
        let title: String
        let sub: String
    }

    /// Pace, heart rate and height along the workout; empty without a distance series.
    var trace: [RunTrace.Point] = []
    /// Each route segment's pace, from the fast end (0) to the slow (1).
    var routeShares: [Double] = []
    var effort: Effort? = nil
    /// The heart-rate line split where its zone changes, each run sharing its first point with the
    /// run before so the line stays joined; empty without heart rate or anchors.
    var heartRuns: [HeartRun] = []
    /// The Watch's one-minute recovery after this workout.
    var recovery: Double? = nil
    /// "Run · Dec 6": the title of a shared image, which outlives "today".
    var shareTitle = ""

    /// Nothing on the page comes from a heart rate, as for a session saved without the Watch.
    var hasNoHeartRate: Bool {
        heartRuns.isEmpty && zones.isEmpty && recovery == nil && !stats.contains { $0.label.hasSuffix("bpm") }
    }

    struct HeartRun: Equatable {
        /// 0 for the easiest zone.
        let zone: Int
        let points: [HeartPoint]
    }

    struct HeartPoint: Equatable {
        let time: Date
        let bpm: Double
    }

    /// At most this many points on the heart-rate line.
    static let heartPoints = 240

    /// Apple's effort rating beside the workout's strain.
    struct Effort: Equatable {
        let value: Double
        let word: String
        /// Who rated it, and the band.
        let sub: String
        let strain: Double?
        let footer: String
    }

    static func make(
        record: WorkoutRecord, day: Day, today: Day, detail: WorkoutDetail, anchors: Strain.Anchors?,
        units: Units = Units(), runs: [(day: Day, record: WorkoutRecord)] = [], strain: Double? = nil, calendar: Calendar = .current
    ) -> WorkoutDetailModel {
        let when = day == today ? "today" : Format.shortDate(day, calendar: calendar)
        let seconds = record.end.timeIntervalSince(record.start)
        let metres = record.distance ?? detail.distance.last?.metres
        var stats: [Stat] = []
        if let metres, metres > 0 { stats.append(Stat(value: "\(units.distanceText(metres, digits: 2)) \(units.distanceName)", label: "Distance")) }
        stats.append(Stat(value: Format.elapsed(seconds), label: "Time"))
        if let metres, let pace = Format.pace(seconds: seconds, metres: metres, units: units) {
            stats.append(Stat(value: pace, label: "Pace /\(units.distanceName)"))
        }
        if let average = WorkoutProgress.averageHeartRate(detail.heartRate, end: record.end) {
            stats.append(Stat(value: Format.number(average), label: "Avg bpm"))
        }
        if let maximum = record.maxHeartRate { stats.append(Stat(value: Format.number(maximum), label: "Max bpm")) }
        if let climb = record.elevationGain { stats.append(Stat(value: "\(Format.number(climb)) m", label: "Climb")) }
        if metres != nil, let cadence = RunTrace.cadence(steps: detail.steps, seconds: seconds) {
            stats.append(Stat(value: Format.number(cadence), label: "Cadence /min"))
        }
        if let energy = record.activeEnergy { stats.append(Stat(value: units.energyText(energy), label: "\(units.energyName) (Apple)")) }

        let zones = anchors.map { WorkoutProgress.zones(detail.heartRate, end: record.end, anchors: $0) } ?? []
        var model = WorkoutDetailModel(
            title: "\(Format.activity(record.activity)) · \(when) \(Format.clock(record.start, calendar: calendar))",
            stats: stats,
            splits: WorkoutProgress.splits(detail.distance, every: units.distance.metres),
            zones: Self.zones(zones),
            how: zones.reduce(0, +) > 0 ? HowItWorks.workout(zones: anchors.map(zoneRanges) ?? [], anchors: anchors) : nil,
            route: detail.route,
            bestFiveKm: WorkoutProgress.bestEffort(detail.distance, metres: WorkoutsModel.effortMetres),
            jump: RunJump.jump(record, runs: runs).map { jump in
                let longest = "\(units.distanceText(jump.longest.metres, digits: 1)) \(units.distanceName)"
                return Note(title: "\(Format.number(jump.share * 100))% past your longest run in \(RunJump.days) days",
                            sub: "Your longest was \(longest) on \(Format.shortDate(jump.longest.day, calendar: calendar)). Jumps of 10–30% came with 1.64 times the injury rate in 5,205 runners. Keep the next few runs nearer \(longest).")
            }
        )
        model.trace = RunTrace.points(detail, start: record.start, end: record.end)
        model.routeShares = RunTrace.shares(detail.route)
        model.effort = detail.effort.map { Self.effort($0, strain: strain) }
        model.heartRuns = anchors.map { heartRuns(detail.heartRate, anchors: $0) } ?? []
        model.recovery = detail.recovery
        model.shareTitle = "\(Format.activity(record.activity)) · \(Format.shortDate(day, calendar: calendar))"
        return model
    }

    /// The shared image: the route by pace, the first three numbers and the average heart rate.
    var shareCard: ShareCard {
        ShareCard(title: shareTitle,
                  numbers: stats.prefix(3).map { ShareCard.Number(value: $0.value, label: $0.label) },
                  foot: stats.first { $0.label == "Avg bpm" }.map { "Average \($0.value) bpm" } ?? "",
                  route: route, routeShares: routeShares)
    }

    /// "Fell in the first minute, the Watch's reading", with the slow band named when inside it.
    static func recoveryWords(_ bpm: Double) -> String {
        bpm <= Fitness.slowRecovery
            ? "Fell in the first minute; \(Format.number(Fitness.slowRecovery)) or less is the slow band"
            : "Fell in the first minute, the Watch's reading"
    }

    static func heartRuns(_ samples: [HeartRateSample], anchors: Strain.Anchors) -> [HeartRun] {
        let sorted = samples.sorted { $0.time < $1.time }
        let every = max(1, Int((Double(sorted.count) / Double(heartPoints)).rounded(.up)))
        let kept = stride(from: 0, to: sorted.count, by: every).map { sorted[$0] }
        var runs: [HeartRun] = []
        for sample in kept {
            let intensity = anchors.intensity(sample.bpm)
            let zone = WorkoutProgress.zoneFloors.lastIndex { intensity >= $0 }.map { $0 + 1 } ?? 0
            let point = HeartPoint(time: sample.time, bpm: sample.bpm)
            if let last = runs.last, last.zone == zone {
                runs[runs.count - 1] = HeartRun(zone: zone, points: last.points + [point])
            } else {
                if let last = runs.last { runs[runs.count - 1] = HeartRun(zone: last.zone, points: last.points + [point]) }
                runs.append(HeartRun(zone: zone, points: [point]))
            }
        }
        return runs
    }

    static func effort(_ effort: WorkoutEffort, strain: Double?) -> Effort {
        Effort(
            value: effort.value,
            word: effort.word,
            sub: "\(effort.isEstimate ? "The Watch's estimate" : "You rated it on the Watch") · \(effort.word)",
            strain: strain,
            footer: effort.isEstimate
                ? "Strain is what your heart did; the Watch estimates effort from heart rate and pace. Rate it on the Watch after a workout and yours shows instead."
                : "Strain is what your heart did; effort is how it felt. A workout that felt harder than its strain can mean tired legs."
        )
    }

    static func zones(_ seconds: [Double]) -> [Zone] {
        guard let most = seconds.max(), most > 0, seconds.count == zoneNames.count else { return [] }
        return seconds.indices.map { (index: Int) -> Zone in
            Zone(number: index + 1, name: zoneNames[index], seconds: seconds[index], share: seconds[index] / most, time: zoneTime(seconds[index]))
        }
    }

    /// Seconds below a minute, so a short zone doesn't read as none.
    static func zoneTime(_ seconds: Double) -> String {
        let whole = Int(seconds.rounded())
        return (1..<60).contains(whole) ? "\(whole) s" : Format.duration(seconds)
    }

    /// "most time: easy".
    static func mostTime(_ zones: [Zone]) -> String? {
        zones.max { $0.seconds < $1.seconds }.map { "most time: \($0.name.lowercased())" }
    }

    /// Each zone's heart rate: "up to 134", "134 to 147", "174 and up".
    static func zoneRanges(_ anchors: Strain.Anchors) -> [String] {
        let floors = WorkoutProgress.zoneFloors.map { (floor: Double) -> String in
            Format.number(anchors.restingHeartRate + floor * (anchors.maximumHeartRate - anchors.restingHeartRate))
        }
        guard let first = floors.first, let last = floors.last else { return [] }
        return ["up to \(first)"] + zip(floors, floors.dropFirst()).map { "\($0) to \($1)" } + ["\(last) and up"]
    }

    /// "Fastest km: 5th." for the splits footer; nil with fewer than two full splits.
    static func fastestNote(_ splits: [WorkoutProgress.Split], units: Units = Units()) -> String? {
        let full = splits.enumerated().filter { $0.element.metres >= units.distance.metres }
        guard full.count >= 2, let fastest = full.min(by: { $0.element.pace < $1.element.pace }) else { return nil }
        return "Longer bar: faster. Fastest \(units.distanceName): \(Format.ordinal(fastest.offset + 1))."
    }
}

extension WorkoutDetailModel {
    /// Match recorded distance, without assuming the same route or conditions.
    static func earlierRun(_ record: WorkoutRecord, runs: [(day: Day, record: WorkoutRecord)]) -> (day: Day, record: WorkoutRecord)? {
        guard record.isRun, let distance = record.distance, distance > 0, record.end > record.start else { return nil }
        return runs.filter { candidate in
            let other = candidate.record
            guard other.isRun, other.end <= record.start, other.end > other.start, let metres = other.distance else { return false }
            return abs(metres - distance) <= distance * 0.05
        }.max { $0.record.start < $1.record.start }
    }
}
