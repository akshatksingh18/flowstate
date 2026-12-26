import Foundation

/// How the lift screens word loads, sets, rest and dates. Pure, so tests pin the wording.
enum LiftText {
    static func mode(_ mode: LoadMode) -> String {
        switch mode {
        case .platesPerSide: "Plates per side"
        case .perHand: "Per hand"
        case .stack: "Stack"
        case .weightLoaded: "Plate-loaded"
        case .addedWeight: "Added weight"
        case .total: "Total"
        case .timed: "Timed hold"
        }
    }

    /// What the number means, for the load menu.
    static func modeHint(_ mode: LoadMode) -> String {
        switch mode {
        case .platesPerSide: "Barbell, bar not counted"
        case .perHand: "One dumbbell or kettlebell"
        case .stack: "The machine's pin"
        case .weightLoaded: "Plates on a machine"
        case .addedWeight: "On top of bodyweight"
        case .total: "Everything, bar included"
        case .timed: "Planks, hangs and carries, in seconds. The load is any weight you hold"
        }
    }

    /// "77.5", "80", "1.25": up to two decimals, no grouping.
    static func load(_ value: Double, locale: Locale = .current) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(locale))
    }

    /// "reps", or "seconds" for a timed exercise.
    static func repsUnit(_ mode: LoadMode) -> String { mode == .timed ? "seconds" : "reps" }

    /// "77.5 × 8"; a bodyweight set of an added-weight exercise is "BW × 12", a timed one "45 s" or "20 × 45 s".
    static func set(load: Double, reps: Int, mode: LoadMode, locale: Locale = .current) -> String {
        set(load: load, repsText: "\(reps)", mode: mode, locale: locale)
    }

    static func set(load: Double, repsText reps: String, mode: LoadMode, locale: Locale = .current) -> String {
        if mode == .timed { return load == 0 ? "\(reps) s" : "\(self.load(load, locale: locale)) × \(reps) s" }
        let weight = mode == .addedWeight && load == 0 ? "BW" : self.load(load, locale: locale)
        return "\(weight) × \(reps)"
    }

    static func set(_ set: LiftSet, mode: LoadMode, locale: Locale = .current) -> String {
        self.set(load: set.load, repsText: reps(set), mode: mode, locale: locale)
    }

    /// "8", or "8/7" with the left side first.
    static func reps(_ set: LiftSet) -> String {
        set.sides.map { "\($0.left)/\($0.right)" } ?? "\(set.reps)"
    }

    /// "Load in kg, then reps on the left and on the right.", over the fields that correct a set.
    static func correctHint(_ exercise: LiftExercise, sides: Bool) -> String {
        "Load in \(exercise.unit.rawValue), then \(repsUnit(exercise.loadMode))\(sides ? " on the left and on the right" : "")."
    }

    /// A set outside a table, with its unit only when it has a load: "10 × 12 kg", "50 s".
    static func setWithUnit(_ set: LiftSet, mode: LoadMode, unit: LoadUnit, locale: Locale = .current) -> String {
        self.set(set, mode: mode, locale: locale) + (set.load > 0 ? " \(unit.rawValue)" : "")
    }

    /// The load typed. Left empty it is zero where a set often has none (a hold, or only the body's
    /// weight), and otherwise nil, as it is when it isn't a number.
    static func typedLoad(_ text: String, mode: LoadMode, locale: Locale = .current) -> Double? {
        if text.trimmingCharacters(in: .whitespaces).isEmpty { return mode == .timed || mode == .addedWeight ? 0 : nil }
        return FoodForm.number(text, locale: locale)
    }

    /// "Each side: 45 + 10", with the bar named when the load counts it; nil when the load isn't a
    /// barbell's.
    static func plates(load: Double, mode: LoadMode, unit: LoadUnit, sizes: [Double]? = nil, locale: Locale = .current) -> String? {
        guard let side = LiftPlates.side(load: load, mode: mode, unit: unit) else { return nil }
        let weight = "\(self.load(LiftPlates.bar(unit), locale: locale)) \(unit.rawValue)"
        let bar = mode == .total ? " (\(weight) bar)" : ""
        let (stacks, left) = LiftPlates.plates(side, unit: unit, sizes: sizes)
        let over = left > 0 ? "\(self.load(left, locale: locale)) \(unit.rawValue) that no plate makes" : nil
        guard !stacks.isEmpty else {
            return over.map { "Each side: \($0)\(bar)" } ?? (mode == .total ? "Just the bar, \(weight)" : "Just the bar")
        }
        let plates = stacks.map { $0.count == 1 ? self.load($0.size, locale: locale) : "\($0.count) × \(self.load($0.size, locale: locale))" }
            .joined(separator: " + ")
        return "Each side: \(plates)\(over.map { ", and \($0)" } ?? "")\(bar)"
    }

    /// The running session on the tab bar: "Push day · rest 1:24", or its minutes between rests.
    static func running(_ session: LiftWorkout, restLeft: TimeInterval, now: Date) -> String {
        let name = session.splitName ?? "Lift session"
        return restLeft > 0 ? "\(name) · rest \(rest(Int(restLeft.rounded(.up))))" : "\(name) · \(minutes(from: session.startedAt, to: now)) min"
    }

    /// "3 exercises, 2 sets each".
    static func shortPlan(_ short: LiftPlan.Short, of split: LiftSplit) -> String {
        "\(count(short.kept, "exercise", "exercises")), \(count(short.setsEach, "set", "sets")) each"
    }

    /// "2:30".
    static func rest(_ seconds: Int) -> String {
        let total = max(0, seconds)
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    /// "+0:25", rest run over.
    static func over(_ seconds: Int) -> String {
        "+" + rest(seconds)
    }

    /// "2 minutes 30 seconds", for VoiceOver.
    static func spoken(_ seconds: Int) -> String {
        let total = max(0, seconds), wholeMinutes = total / 60, leftOver = total % 60
        var parts: [String] = []
        if wholeMinutes > 0 { parts.append(count(wholeMinutes, "minute", "minutes")) }
        if leftOver > 0 || wholeMinutes == 0 { parts.append(count(leftOver, "second", "seconds")) }
        return parts.joined(separator: " ")
    }

    /// "today", "yesterday", the weekday within the last week, else the date.
    static func when(_ date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let day = Day(date, calendar: calendar)
        let today = Day(now, calendar: calendar)
        let days = calendar.dateComponents([.day], from: day.start(calendar: calendar), to: today.start(calendar: calendar)).day ?? 0
        switch days {
        case 0: return "today"
        case 1: return "yesterday"
        case 2...6: return Format.weekday(day, wide: true, calendar: calendar, locale: locale)
        default: return Format.shortDate(day, calendar: calendar, locale: locale)
        }
    }

    /// "Plates per side · 3 sets of 8–10 · rest 2:30", with the setup when there is one.
    static func detail(_ exercise: LiftSplit.Exercise, sets today: Int? = nil) -> String {
        var parts = [mode(exercise.loadMode)]
        if !exercise.equipmentNote.isEmpty { parts.append(exercise.equipmentNote) }
        let count = today ?? exercise.sets
        let sets = count == 1 ? "1 set" : "\(count) sets"
        parts.append(exercise.repRange.map { "\(sets) of \($0.low)–\($0.high)\(exercise.loadMode == .timed ? " s" : "")" } ?? sets)
        parts.append("rest \(rest(exercise.rest))")
        return parts.joined(separator: " · ")
    }

    /// "W" for a warm-up, "D" for a drop set, else the set's place among the straight sets.
    static func number(_ set: LiftSet, in exercise: LiftExercise) -> String {
        if set.isDrop { return "D" }
        guard !set.isWarmUp, let index = exercise.working.firstIndex(where: { $0.id == set.id }) else { return "W" }
        return "\(index + 1)"
    }

    /// "Aim: 8 to 10 reps. When every set reaches 10, go up to 90 lb."
    static func aim(_ range: RepRange, _ aim: RepRange.Aim, unit: LoadUnit, mode: LoadMode = .total, locale: Locale = .current) -> String {
        let reps = "Aim: \(range.low) to \(range.high) \(repsUnit(mode))."
        switch aim {
        case .reach(nil):
            return reps
        case .reach(let next?):
            return "\(reps) When every set reaches \(range.high), go up to \(load(next, locale: locale)) \(unit.rawValue)."
        case .goUp(let next, let today):
            let weight = "\(load(next, locale: locale)) \(unit.rawValue)"
            return today ? "Every set reached \(range.high): go up to \(weight) next time."
                : "\(reps) Every set reached \(range.high) last time, so go up to \(weight)."
        }
    }

    /// The footer while warming up with no warm-ups of last time to repeat.
    static let warmUpRamp = "Warm-ups: 6 reps at 40%, then at 80% of today's load."

    /// "Stack · lb · 14 sessions · last today", under an exercise of the library.
    static func libraryLine(_ entry: LiftLibrary.Entry, now: Date) -> String {
        var parts = [mode(entry.exercise.loadMode)]
        if !entry.exercise.equipmentNote.isEmpty { parts.append(entry.exercise.equipmentNote) }
        parts.append(entry.exercise.unit.rawValue)
        parts.append(count(entry.sessions.count, "session", "sessions"))
        if let last = entry.lastDone { parts.append("last \(when(last, now: now))") }
        return parts.joined(separator: " · ")
    }

    /// "+6%", "−2%", "+2 reps", "level", "stalled" or "new", beside an exercise of the library;
    /// nil when its sessions can't be compared.
    static func trendShort(_ trend: LiftProgress.Trend, mode: LoadMode = .total) -> String? {
        switch trend {
        case .tooFew: "new"
        case .incomparable: nil
        case .stalled: "stalled"
        case .level: "level"
        case .up(let change, let byEstimate, _, _, _): "+" + amount(change, byEstimate, mode)
        case .down(let change, let byEstimate, _, _, _): "−" + amount(change, byEstimate, mode)
        }
    }

    /// "Up 4% over the last 6 sessions", under an exercise's chart; nil with one session.
    static func trendLine(_ trend: LiftProgress.Trend, mode: LoadMode = .total) -> String? {
        switch trend {
        case .tooFew: nil
        case .incomparable: "Earlier best sets were at other loads, so their \(repsUnit(mode)) can't be compared."
        case .stalled: stall(trend)
        case .level(let sessions, _, _): "Level over the last \(sessions) sessions."
        case .up(let change, let byEstimate, let sessions, _, _):
            "Up \(amount(change, byEstimate, mode))\(byEstimate ? "" : " at the same load") over the last \(sessions) sessions."
        case .down(let change, let byEstimate, let sessions, _, _):
            "Down \(amount(change, byEstimate, mode))\(byEstimate ? "" : " at the same load") over the last \(sessions) sessions."
        }
    }

    /// "6%" with the estimate, "2 reps" without.
    private static func amount(_ change: Double, _ byEstimate: Bool, _ mode: LoadMode) -> String {
        let whole = Int(abs(change).rounded())
        return byEstimate ? "\(whole)%" : mode == .timed ? "\(whole) s" : count(whole, "rep", "reps")
    }

    /// "No new best in your last 3 sessions." when the trend has stalled; nil otherwise.
    static func stall(_ trend: LiftProgress.Trend) -> String? {
        trend == .stalled ? "No new best in your last 3 sessions." : nil
    }

    /// "8 reps last time; one more today." when the first set offers one rep over last time's first.
    static func oneMore(last: LiftSet?, offered: Int?, mode: LoadMode = .total) -> String? {
        guard let last, let offered, offered > last.reps else { return nil }
        if mode == .timed { return "\(last.reps) seconds last time; \(offered - last.reps) more today." }
        guard offered == last.reps + 1 else { return nil }
        return "\(last.reps) \(last.reps == 1 ? "rep" : "reps") last time; one more today."
    }

    /// "2 left", "none left", "4 or more left".
    static func left(_ reps: Int) -> String {
        switch reps {
        case ...0: "none left"
        case LiftSet.mostRepsLeft...: "\(LiftSet.mostRepsLeft) or more left"
        default: "\(reps) left"
        }
    }

    static func muscle(_ muscle: Muscle) -> String {
        muscle.rawValue.capitalizedFirst
    }

    /// "Chest, helped by shoulders and triceps".
    static func muscles(_ work: MuscleWork) -> String {
        let main = list(work.main.map(\.rawValue))
        let helping = list(work.helping.map(\.rawValue))
        if main.isEmpty { return helping.isEmpty ? "None" : "Helps \(helping)" }
        return (helping.isEmpty ? main : "\(main), helped by \(helping)").capitalizedFirst
    }

    /// "chest", "chest and back", "chest, back and abs".
    static func list(_ words: [String]) -> String {
        guard let last = words.last, words.count > 1 else { return words.first ?? "" }
        return "\(words.dropLast().joined(separator: ", ")) and \(last)"
    }

    /// "9 / ~8", sets this week beside a usual week's; "9" with no usual.
    static func muscleSets(_ row: MuscleWeek.Row, locale: Locale = .current) -> String {
        half(row.sets, locale: locale)
    }

    /// "usual 5½", under the muscle's name; nil before a usual week.
    static func muscleUsual(_ row: MuscleWeek.Row, locale: Locale = .current) -> String? {
        row.usual.map { "usual \(half($0, locale: locale))" }
    }

    /// "6½", "½", "6": a helper muscle counts half a set.
    static func half(_ value: Double, locale: Locale = .current) -> String {
        let whole = value.rounded(.down)
        guard abs(value - whole - 0.5) < 0.01 else {
            return value.formatted(.number.precision(.fractionLength(0...1)).locale(locale))
        }
        return whole == 0 ? "½" : "\(Format.number(whole, locale: locale))½"
    }

    /// What stands under the muscle bars.
    /// The muscle picture in words: "Trained this week: chest and triceps. Not yet: back."
    static func figure(_ week: MuscleWeek) -> String {
        let trained = week.rows.filter { $0.sets > 0 }.map(\.muscle.rawValue)
        var text = trained.isEmpty ? "No muscles trained yet this week." : "Trained this week: \(list(trained))."
        if !trained.isEmpty, !week.missing.isEmpty { text += " Not yet: \(list(week.missing.map(\.rawValue)))." }
        return text
    }

    /// What deleting a finished session takes with it.
    static func deleteNote(_ workout: LiftWorkout) -> String {
        workout.healthWorkoutID == nil
            ? "Its sets leave the lift log and its records."
            : "Its sets leave the lift log and its records. The workout saved to Apple Health stays there; delete it in the Health app."
    }

    static func muscleNote(_ week: MuscleWeek) -> String {
        var parts: [String] = []
        if week.rows.contains(where: { $0.usual != nil }) { parts.append("The white mark is your usual week, not a target.") }
        parts.append("A helper muscle counts as half a set.")
        if !week.missing.isEmpty, week.missing.count < week.rows.count { parts.append("None yet this week for \(list(week.missing.map(\.rawValue))).") }
        if !week.unknown.isEmpty {
            parts.append("Not counted: \(list(week.unknown)). Choose the muscles where you edit the exercise in your split.")
        }
        return parts.joined(separator: " ")
    }

    /// "+3% · 1-rep max about", "+5% · best set lately", "Within 2%, no clear change".
    static func strength(_ trend: StrengthTrend) -> String {
        guard trend.isClear else { return "Within \(Int(StrengthTrend.noise))%, no clear change" }
        let percent = "\(trend.change < 0 ? "−" : "+")\(Int(abs(trend.change).rounded()))%"
        return "\(percent) · \(trend.oneRepMax == nil ? "best set lately" : "1-rep max about")"
    }

    /// Whole minutes of a session, at least 1.
    static func minutes(from start: Date, to end: Date) -> Int {
        max(1, Int((end.timeIntervalSince(start) / 60).rounded()))
    }

    static func count(_ value: Int, _ one: String, _ many: String) -> String {
        "\(value) \(value == 1 ? one : many)"
    }

    /// The finish summary's calories: "56% of sets for big muscles (back) · 4.3 × your resting
    /// rate · afterburn included", and the range "250–420".
    static func calories(_ energy: LiftEnergy, units: Units = Units(), locale: Locale = .current) -> (sub: String, value: String) {
        let rate = "\(Format.number(energy.met, digits: 1, locale: locale)) × your resting rate"
        let why = energy.dense ? "Most sets under a minute apart"
            : energy.big.isEmpty ? "No leg, glute or back sets"
            : "\(Format.number(energy.bigShare * 100, locale: locale))% of sets for big muscles (\(list(energy.big.map(\.rawValue))))"
        var parts = [why, rate, "afterburn included"]
        if energy.longGaps > 0 {
            parts.append(energy.longGaps == 1 ? "one \(Format.duration(energy.gapMinutes * 60)) gap counted as awake time"
                         : "\(energy.longGaps) gaps, \(Format.duration(energy.gapMinutes * 60)), counted as awake time")
        }
        return (parts.joined(separator: " · "),
                "\(units.energyText(energy.low, locale: locale))–\(units.energyText(energy.high, locale: locale))")
    }
}
