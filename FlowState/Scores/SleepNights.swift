import Foundation

/// One sleep-analysis sample, reduced to what the night summary needs.
struct SleepSegment: Equatable {
    enum Stage: String, Codable, CaseIterable {
        case awake, core, deep, rem, unspecified, inBed
        var isAsleep: Bool { self == .core || self == .deep || self == .rem || self == .unspecified }
    }

    let start: Date
    let end: Date
    let stage: Stage
    let fromWatch: Bool
    /// Where it was slept, when Health recorded it; nil reads it in the phone's own zone.
    var timeZone: TimeZone?

    var interval: DateInterval { DateInterval(start: start, end: max(start, end)) }
}

/// A sleep session assigned to the day it ends on.
struct SleepNight: Equatable, Codable {
    let start: Date
    let end: Date
    let asleepSeconds: Double
    let awakeSeconds: Double
    /// Seconds per asleep stage (`core`, `deep`, `rem`, `unspecified`).
    let stageSeconds: [String: Double]
    /// Awake segments between the first and last asleep segment.
    let interruptions: Int
    let fromWatch: Bool
    /// The session's segments in time order, for the Sleep page's timeline only; nil on days stored
    /// before it was kept.
    var phases: [Phase]?

    struct Phase: Equatable, Codable {
        let start: Date
        let end: Date
        let stage: SleepSegment.Stage
    }

    var window: DateInterval { DateInterval(start: start, end: end) }
}

enum SleepNights {
    /// Asleep segments further apart than this start a new session (a nap, or a separate night).
    static let sessionGap: TimeInterval = 2 * 3600

    struct Result: Equatable {
        /// The longest session ending on each day.
        let main: [Day: SleepNight]
        /// Every other session ending on each day.
        let naps: [Day: [SleepNight]]
    }

    /// Groups samples into sessions, keeps only Watch samples in a session that has any (other
    /// sources overlap the Watch and would double count), merges overlaps, and assigns each
    /// session to the day it ends on, in the zone it was slept in when Health says (so a flight
    /// never moves a night to another morning), else in `calendar`'s. `inBed` never counts as sleep.
    static func group(_ segments: [SleepSegment], calendar: Calendar = .current) -> Result {
        var main: [Day: SleepNight] = [:]
        var naps: [Day: [SleepNight]] = [:]
        for session in sessions(segments) {
            guard let night = summarize(session) else { continue }
            let day = Day(night.end, calendar: zoned(calendar, session))
            if let current = main[day] {
                if night.asleepSeconds > current.asleepSeconds {
                    naps[day, default: []].append(current)
                    main[day] = night
                } else {
                    naps[day, default: []].append(night)
                }
            } else {
                main[day] = night
            }
        }
        return Result(main: main, naps: naps.mapValues { $0.sorted { $0.start < $1.start } })
    }

    /// `calendar` in the zone of the session's last asleep segment, when Health recorded one.
    private static func zoned(_ calendar: Calendar, _ session: [SleepSegment]) -> Calendar {
        guard let zone = session.filter(\.stage.isAsleep).max(by: { $0.end < $1.end })?.timeZone else { return calendar }
        var zoned = calendar
        zoned.timeZone = zone
        return zoned
    }

    /// Clusters asleep segments by gap, then attaches the awake segments that fall inside each.
    private static func sessions(_ segments: [SleepSegment]) -> [[SleepSegment]] {
        let asleep = segments.filter(\.stage.isAsleep).sorted { $0.start < $1.start }
        var clusters: [(window: DateInterval, members: [SleepSegment])] = []
        for segment in asleep {
            if let last = clusters.last, segment.start <= last.window.end.addingTimeInterval(sessionGap) {
                let end = max(last.window.end, segment.end)
                clusters[clusters.count - 1] = (DateInterval(start: last.window.start, end: end), last.members + [segment])
            } else {
                clusters.append((segment.interval, [segment]))
            }
        }
        let awake = segments.filter { $0.stage == .awake }
        return clusters.map { cluster in
            cluster.members + awake.filter { $0.start >= cluster.window.start && $0.end <= cluster.window.end }
        }
    }

    private static func summarize(_ session: [SleepSegment]) -> SleepNight? {
        let fromWatch = session.contains(where: \.fromWatch)
        let used = fromWatch ? session.filter(\.fromWatch) : session
        let asleep = used.filter(\.stage.isAsleep)
        guard let first = asleep.map(\.start).min(), let last = asleep.map(\.end).max() else { return nil }

        var stageSeconds: [String: Double] = [:]
        for stage in SleepSegment.Stage.allCases where stage.isAsleep {
            let seconds = unionSeconds(asleep.filter { $0.stage == stage }.map(\.interval))
            if seconds > 0 { stageSeconds[stage.rawValue] = seconds }
        }
        let awake = used.filter { $0.stage == .awake && $0.start >= first && $0.end <= last }
        return SleepNight(
            start: first,
            end: last,
            asleepSeconds: unionSeconds(asleep.map(\.interval)),
            awakeSeconds: unionSeconds(awake.map(\.interval)),
            stageSeconds: stageSeconds,
            interruptions: awake.count,
            fromWatch: fromWatch,
            phases: (asleep + awake).sorted { $0.start < $1.start }.map { .init(start: $0.start, end: $0.end, stage: $0.stage) }
        )
    }

    /// Total length covered by the intervals, counting overlaps once.
    static func unionSeconds(_ intervals: [DateInterval]) -> Double {
        var total = 0.0
        var current: DateInterval?
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let open = current, interval.start <= open.end {
                current = DateInterval(start: open.start, end: max(open.end, interval.end))
            } else {
                total += current?.duration ?? 0
                current = interval
            }
        }
        return total + (current?.duration ?? 0)
    }
}
