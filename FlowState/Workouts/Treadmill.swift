import Foundation

/// A treadmill or stair climber session logged in FlowState: started and finished in the app, with
/// a new segment each time the speed, incline, step rate or rails change. Its calories come from the
/// segments, not the Watch. Rules and sources: scores.md.
struct TreadmillSession: StoredValue {
    static let kind = "treadmillSession"

    enum Mode: String, Codable, CaseIterable, Equatable {
        case walk, run, stairs
    }

    struct Segment: Codable, Equatable {
        let start: Date
        var mode: Mode
        /// m/s; walk and run.
        var speed: Double?
        /// %; walk and run.
        var grade: Double?
        /// Stair climber steps a minute.
        var stepsPerMinute: Double?
        /// Hands on the front rail; walk only.
        var rails: Bool?

        var holdsRails: Bool { mode == .walk && rails == true }
    }

    var id = UUID()
    var startedAt: Date
    var endedAt: Date?
    var segments: [Segment]

    var date: Date { startedAt }
    var isActive: Bool { endedAt == nil }

    /// The machine it is on now, for a session still running; the finished one is named by `mode()`.
    var liveTitle: String { Treadmill.title(segments.last?.mode ?? .walk) }

    /// The mode with the most minutes, for the session's name.
    func mode(now: Date = .now) -> Mode {
        let spans = spans(until: now)
        return Mode.allCases.max { mode, other in
            spans.filter { $0.segment.mode == mode }.map(\.interval.duration).reduce(0, +)
                < spans.filter { $0.segment.mode == other }.map(\.interval.duration).reduce(0, +)
        } ?? .walk
    }

    /// Each segment with its time, up to the end or `now`.
    func spans(until now: Date = .now) -> [(segment: Segment, interval: DateInterval)] {
        let stop = endedAt ?? now
        return segments.indices.compactMap { index in
            let start = segments[index].start
            let end = min(stop, index + 1 < segments.count ? segments[index + 1].start : stop)
            return end > start ? (segments[index], DateInterval(start: start, end: end)) : nil
        }
    }

    /// Changes the current segment, or starts a new one; a change within 30 s of the last edits it.
    mutating func set(at date: Date = .now, _ change: (inout Segment) -> Void) {
        guard var segment = segments.last else { return }
        change(&segment)
        if segment == segments.last { return }
        if date.timeIntervalSince(segment.start) < Self.mergeSeconds {
            segments[segments.count - 1] = segment
            if segments.count > 1, segment.sameSettings(as: segments[segments.count - 2]) { segments.removeLast() }
        } else {
            segments.append(Segment(start: date, mode: segment.mode, speed: segment.speed, grade: segment.grade,
                                    stepsPerMinute: segment.stepsPerMinute, rails: segment.rails))
        }
    }

    static let mergeSeconds: TimeInterval = 30

    static func start(at date: Date = .now, mode: Mode = .walk) -> TreadmillSession {
        TreadmillSession(startedAt: date, endedAt: nil, segments: [Segment(start: date, mode: mode, speed: Treadmill.defaultSpeed(mode),
                                                                            grade: mode == .stairs ? nil : 0,
                                                                            stepsPerMinute: mode == .stairs ? 60 : nil, rails: nil)])
    }
}

extension TreadmillSession.Segment {
    func sameSettings(as other: Self) -> Bool {
        mode == other.mode && speed == other.speed && grade == other.grade && stepsPerMinute == other.stepsPerMinute && rails == other.rails
    }
}

/// The treadmill and stair climber equations. Pure.
enum Treadmill {
    static let metresPerSecondPerMph = 0.44704
    static let joulesPerKilocalorie = 4_184.0
    /// kcal per litre of oxygen.
    static let kilocaloriesPerLitre = 5.0
    static let speedRange = 0.4...8.9
    static let gradeRange = 0.0...15.0
    static let stepsRange = 20.0...180.0

    static func defaultSpeed(_ mode: TreadmillSession.Mode) -> Double? {
        switch mode {
        case .walk: 3.0 * metresPerSecondPerMph
        case .run: 6.0 * metresPerSecondPerMph
        case .stairs: nil
        }
    }

    /// Load Carriage Decision Aid (Looney 2019), gross W/kg; `speed` m/s, `grade` %.
    static func walkingWatts(speed: Double, grade: Double) -> Double {
        1.44 + 1.94 * pow(speed, 0.43) + 0.24 * pow(speed, 4)
            + 0.34 * speed * grade * (1 - pow(1.05, 1 - pow(1.1, grade + 32)))
    }

    /// ACSM running, gross mL/kg/min.
    static func runningOxygen(speed: Double, grade: Double) -> Double {
        let metresPerMinute = speed * 60
        return 3.5 + 0.2 * metresPerMinute + 0.9 * metresPerMinute * grade / 100
    }

    /// ACSM stepping with 0.2 m steps, climbing only, gross mL/kg/min.
    static func climbingOxygen(stepsPerMinute: Double) -> Double {
        3.5 + 0.2 * stepsPerMinute / 2 + 1.8 * 0.2 * stepsPerMinute
    }

    /// The share holding the front rail takes off a walk: 16% at 4% grade, 26% at 12% (Hoover), between
    /// in a line, none on the flat.
    static func railsCut(grade: Double) -> Double {
        grade <= 0 ? 0 : min(0.26, 0.16 + max(0, grade - 4) / 8 * 0.10)
    }

    /// kcal a minute, resting rate included.
    static func perMinute(_ segment: TreadmillSession.Segment, kilograms: Double) -> Double {
        let grade = segment.grade ?? 0
        switch segment.mode {
        case .walk:
            let gross = walkingWatts(speed: segment.speed ?? 0, grade: grade) * kilograms * 60 / joulesPerKilocalorie
            return segment.holdsRails ? gross * (1 - railsCut(grade: grade)) : gross
        case .run:
            return runningOxygen(speed: segment.speed ?? 0, grade: grade) * kilograms / 1_000 * kilocaloriesPerLitre
        case .stairs:
            return climbingOxygen(stepsPerMinute: segment.stepsPerMinute ?? 0) * kilograms / 1_000 * kilocaloriesPerLitre
        }
    }

    /// The session's calories up to its end or `now`.
    static func kilocalories(_ session: TreadmillSession, kilograms: Double, now: Date = .now) -> Double {
        session.spans(until: now).map { perMinute($0.segment, kilograms: kilograms) * $0.interval.duration / 60 }.reduce(0, +)
    }

    /// Metres on the belt; a stair climber covers none.
    static func metres(_ session: TreadmillSession, now: Date = .now) -> Double {
        session.spans(until: now).map { $0.segment.mode == .stairs ? 0 : ($0.segment.speed ?? 0) * $0.interval.duration }.reduce(0, +)
    }

    /// The `HKWorkoutActivityType` a mode is listed as: walking, running or stair climbing.
    static func activity(_ mode: TreadmillSession.Mode) -> UInt {
        switch mode {
        case .walk: WorkoutRecord.walking
        case .run: WorkoutRecord.running
        case .stairs: 44
        }
    }

    static func title(_ mode: TreadmillSession.Mode) -> String {
        switch mode {
        case .walk: "Treadmill walk"
        case .run: "Treadmill run"
        case .stairs: "Stair climber"
        }
    }

    /// The session as the day counts it.
    static func energy(_ session: TreadmillSession, kilograms: Double, now: Date = .now) -> Energy.Session? {
        let end = session.endedAt ?? now
        guard end > session.startedAt else { return nil }
        return Energy.Session(kind: .treadmill, id: session.id, title: title(session.mode(now: now)), interval: DateInterval(start: session.startedAt, end: end),
                              kilocalories: kilocalories(session, kilograms: kilograms, now: now), metres: metres(session, now: now))
    }
}
