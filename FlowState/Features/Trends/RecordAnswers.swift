import Foundation

/// Answers only from local records. Each result carries its own comparison window or date.
struct RecordAnswers {
    struct Answer {
        let title: String
        let detail: String
        var day: Day?
    }

    enum Question: String, CaseIterable {
        case muscle = "When did I last train back?"
        case progress = "Which lifts improved in eight weeks?"
        case meals = "What do I eat on busy days?"
        case sleep = "Sleep after training vs rest?"
        case gap = "Last full week off?"
        case duration = "Which workouts run over time?"
    }

    let today: Day
    let prefs: Preferences
    let sessions: [LiftWorkout]
    let meals: [FoodEntry]
    let sleep: [Day: Double]
    let training: Set<Day>
    let improvements: [StrengthTrend]
    let names: [String]

    init(now: Date, preferences: Preferences, lifts: [LiftWorkout], inputs: [DailyInputs],
         treadmill: [TreadmillSession] = [], food: [FoodEntry] = [], names: [String] = []) {
        today = Day(now)
        prefs = preferences
        sessions = lifts.filter { !$0.isActive && $0.setCount > 0 && $0.startedAt <= now }.sorted { $0.startedAt > $1.startedAt }
        meals = preferences.gentle ? [] : food.sorted { $0.eatenAt > $1.eatenAt }
        self.names = preferences.gentle ? [] : names
        var days = Set(sessions.map { Day($0.startedAt) })
        var nights: [Day: Double] = [:]
        for input in inputs {
            if let value = input.sleep?.asleepSeconds, value > 0 { nights[input.day] = value }
            if !input.workouts.isEmpty { days.insert(input.day) }
        }
        for session in treadmill where session.endedAt != nil { days.insert(Day(session.startedAt)) }
        training = days
        sleep = nights
        improvements = StrengthTrend.all(sessions, now: now).filter { $0.isClear && $0.change > 0 }.sorted { $0.change > $1.change }
    }

    var questions: [Question] { Question.allCases.filter { !prefs.gentle || $0 != .meals } }

    func results(_ query: String) -> [Answer] {
        let lower = query.lowercased()
        let words = lower.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        if words.contains("sleep") { return sleepComparison }
        if words.contains("busy") && !prefs.gentle { return busyMeals }
        if lower.contains("improv") || lower.contains("progress") {
            return improvements.map {
                Answer(title: $0.exercise.name, detail: LiftText.strength($0) + " · \($0.sessions) sessions in 8 weeks")
            }
        }
        if lower.contains("week off") || lower.contains("break from training") { return breakWeek }
        if lower.contains("over time") || lower.contains("longer") || lower.contains("overrun") { return overruns }
        let ignored = Set("what when how much which was were my the did do i last train trained training weight use used for on in session sessions workout workouts".split(separator: " ").map(String.init))
        let tokens = words.filter { !ignored.contains($0) }
        let key = tokens.joined(separator: " ")
        let muscle = Muscle(rawValue: key)
        var found: [Answer] = []
        for workout in sessions {
            let day = Day(workout.startedAt)
            let date = Format.shortDate(day)
            if !key.isEmpty, muscle == nil, let name = workout.splitName, FoodPicker.matches(key, name) {
                found.append(Answer(title: name, detail: "\(date) · \(workout.setCount) sets", day: day))
            }
            for exercise in workout.exercises where !exercise.working.isEmpty {
                let main = (exercise.muscles ?? MuscleWork.guess(exercise.name))?.main ?? []
                let match = muscle.map { main.contains($0) } ?? (!key.isEmpty && FoodPicker.matches(key, exercise.name, exercise.equipmentNote))
                guard match else { continue }
                let sets = exercise.working.map { LiftText.set($0, mode: exercise.loadMode) }.joined(separator: ", ")
                let setup = exercise.equipmentNote.isEmpty ? "" : " · " + exercise.equipmentNote
                let side = exercise.loadMode == .perHand ? " per hand" : exercise.loadMode == .platesPerSide ? " per side" : ""
                found.append(Answer(title: exercise.name, detail: "\(date)\(setup) · \(sets) (\(exercise.unit.rawValue)\(side))", day: day))
            }
            if found.count >= 20 { break }
        }
        if !key.isEmpty && !prefs.gentle && muscle == nil {
            for entry in meals where FoodPicker.matches(key, entry.name, entry.group) {
                found.append(Answer(title: entry.name, detail: Format.shortDate(entry.day) + " · " + entry.slot.title, day: entry.day))
                if found.count >= 30 { break }
            }
            for name in names.filter({ FoodPicker.matches(key, $0) }).prefix(5) {
                found.append(Answer(title: name, detail: "Saved in Food"))
            }
        }
        return found
    }

    var busyMeals: [Answer] {
        let start = today.adding(days: -55)
        let recent = meals.filter { $0.day >= start && $0.day <= today && prefs.dayStyles?[$0.day.key] == .busy }
        let groups = Dictionary(grouping: recent) { $0.group.isEmpty ? $0.name : $0.group }
        let days = Set(recent.map(\.day)).count
        var ranked: [(count: Int, answer: Answer)] = []
        for (name, items) in groups {
            let count = Set(items.map(\.day)).count
            let answer = Answer(title: name, detail: "\(count) of \(days) logged busy days · 8 weeks", day: items.first?.day)
            ranked.append((count, answer))
        }
        ranked.sort { a, b in a.count == b.count ? a.answer.title < b.answer.title : a.count > b.count }
        return ranked.prefix(5).map { $0.answer }
    }

    var sleepComparison: [Answer] {
        var active: [Double] = []
        var off: [Double] = []
        let marked = prefs.rest(through: today)
        for (day, seconds) in sleep where day <= today && day > today.adding(days: -56) {
            let before = day.adding(days: -1)
            if training.contains(before) { active.append(seconds) }
            else if marked.contains(before) { off.append(seconds) }
        }
        return [("After training", active), ("After marked rest", off)].map { title, values in
            let mean = values.count >= 3 ? Statistics.mean(values).map { Format.hoursMinutes($0) } : nil
            return Answer(title: title, detail: (mean ?? "Need 3 nights") + " · \(values.count) nights in 8 weeks")
        }
    }

    var breakWeek: [Answer] {
        let marked = prefs.rest(through: today)
        let end = today.weekStart(weekday: prefs.weekday)
        for index in 1...52 {
            let start = end.adding(days: -7 * index)
            let days = Set((0..<7).map { start.adding(days: $0) })
            if days.isSubset(of: marked), days.isDisjoint(with: training) {
                return [Answer(title: "Full week marked as rest", detail: Format.shortDate(start) + " – " + Format.shortDate(start.adding(days: 6)))]
            }
        }
        return [Answer(title: "No full week marked as rest in 52 weeks", detail: "Missing logs don’t confirm time off.")]
    }

    var overruns: [Answer] {
        let days = today.adding(days: -55)
        let recent = sessions.filter { $0.splitID != nil && $0.plannedMinutes != nil && Day($0.startedAt) >= days }
        var results: [Answer] = []
        for group in Dictionary(grouping: recent, by: \.splitID).values {
            let differences = group.compactMap { session -> Int? in
                guard let end = session.endedAt, let plan = session.plannedMinutes, end > session.startedAt else { return nil }
                return LiftText.minutes(from: session.startedAt, to: end) - plan
            }
            let over = differences.filter { $0 > 0 }
            guard differences.count >= 3, over.count * 3 >= differences.count * 2 else { continue }
            let minutes = over.reduce(0, +) / over.count
            results.append(Answer(title: group.first?.splitName ?? "Workout",
                                  detail: "\(over.count) of \(differences.count) ran long · about \(minutes) min extra on those days"))
        }
        return results.sorted { $0.title < $1.title }
    }

    struct Observation {
        let weekday: Int
        let title: String
        let detail: String
        let extra: Int
    }

    /// Compare complete calendar days, so two short sessions cannot vote twice.
    var observation: Observation? {
        let end = today.weekStart(weekday: prefs.weekday)
        guard prefs.dismissedReviewWeek != end, !prefs.quiet else { return nil }
        let start = end.adding(days: -56)
        var gaps: [Day: Int] = [:]
        for session in sessions {
            let day = Day(session.startedAt)
            guard day >= start, day < end, let plan = session.plannedMinutes, plan > 0,
                  let finish = session.endedAt, finish > session.startedAt, finish <= end.start(),
                  finish.timeIntervalSince(session.startedAt) <= 4 * 3600 else { continue }
            gaps[day, default: 0] += LiftText.minutes(from: session.startedAt, to: finish) - plan
        }
        return (1...7).compactMap { weekday -> Observation? in
            let dates = gaps.keys.filter { WeekPlan.weekday($0) == weekday }
            let late = dates.compactMap { gaps[$0] }.filter { $0 >= 5 }
            guard dates.count >= 3, late.count * 3 >= dates.count * 2,
                  dates.contains(where: { $0 >= end.adding(days: -7) && (gaps[$0] ?? 0) >= 5 }) else { return nil }
            let extra = late.reduce(0, +) / late.count
            let name = Calendar.current.weekdaySymbols[weekday - 1]
            return Observation(weekday: weekday, title: name,
                               detail: "\(late.count) of \(dates.count) \(name) workouts ran long in 8 weeks. About \(extra) min extra on those days.",
                               extra: extra)
        }.max { $0.extra < $1.extra }
    }

    var brief: [Answer] {
        let end = today.weekStart(weekday: prefs.weekday)
        let start = end.adding(days: -7)
        let days = (0..<7).map { start.adding(days: $0) }
        let lifts = sessions.filter { days.contains(Day($0.startedAt)) }
        let trained = training.intersection(days)
        let improved = improvements.filter { trend in
            lifts.contains { workout in workout.exercises.contains { !$0.working.isEmpty && $0.isComparable(with: trend.exercise) } }
        }
        let dates = Format.shortDate(start) + " – " + Format.shortDate(end.adding(days: -1))
        let count = LiftText.count(trained.count, "training day", "training days")
        let strength = LiftText.count(lifts.count, "lift session", "lift sessions")
        var lines = [Answer(title: dates, detail: "\(count) · \(strength)")]
        if !improved.isEmpty {
            lines.append(Answer(title: "Trending up over 8 weeks", detail: improved.prefix(3).map(\.exercise.name).joined(separator: ", ")))
        }
        let changes = days.compactMap { day -> Double? in
            guard let a = sleep[day], let b = sleep[day.adding(days: -7)] else { return nil }
            return a - b
        }
        if changes.count >= 4, let change = Statistics.mean(changes) {
            let minutes = Int((change / 60).rounded())
            let line = minutes == 0 ? "Unchanged" : "\(abs(minutes)) min " + (minutes > 0 ? "longer" : "shorter")
            lines.append(Answer(title: "Sleep vs the prior week", detail: line + " · \(changes.count) matched nights"))
        }
        return lines
    }
}
