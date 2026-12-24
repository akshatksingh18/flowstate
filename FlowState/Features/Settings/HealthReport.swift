import Foundation

/// Only fixed headings and numbers can cross the report boundary. No free text or record identifiers.
struct HealthReport {
    struct Options: Equatable {
        var days = 28
        var nights = true
        var activity = true
        var lifting = true
        var nutrition = false
        var weight = false
        var dates = false

        var selected: Bool { nights || activity || lifting || nutrition || weight }
    }

    let text: String
    let populated: Int

    /// The notes above the first blank line, and the tables below it.
    var sections: (notes: String, tables: String) {
        guard let gap = text.range(of: "\n\n") else { return (text, "") }
        return (String(text[..<gap.lowerBound]), String(text[gap.upperBound...]))
    }

    init(options: Options, today: Day, history: [DailyInputs], profile: Profile, prefs: Preferences,
         sessions: [LiftWorkout], food: [FoodEntry], readings: [WeightReading]) {
        let days = (1...max(1, min(90, options.days))).reversed().map { today.adding(days: -$0) }
        let scores = ScoreHistory(history)
        let weights = Dictionary(uniqueKeysWithValues: BodyProgress.dailyWeights(readings).map { ($0.day, $0.kilograms) })
        let meals = Dictionary(grouping: food, by: \.day)
        let workouts = Dictionary(grouping: sessions.filter {
            !$0.isActive && $0.setCount > 0 && ($0.endedAt ?? .distantFuture) <= today.start()
        }, by: { Day($0.startedAt) })
        var columns: [String] = []
        var rows: [[Double?]] = []
        var partial = 0
        for day in days {
            let input = scores[day]
            var row: [Double?] = []
            func add(_ name: String, _ number: Double?) {
                if rows.isEmpty { columns.append(name) }
                row.append(number.flatMap { $0.isFinite ? $0 : nil })
            }
            if options.nights {
                add("sleep_min", input?.sleep.map { $0.asleepSeconds / 60 })
                add("resting_bpm", input?.restingHeartRate)
                add("sleeping_bpm", input?.sleepingHeartRate)
                add("night_RMSSD_ms", input?.overnightRMSSD)
                add("night_SDNN_ms", input?.overnightSDNN)
                add("breaths_per_min", input?.respiratoryRate)
                add("recovery_score", Recovery.compute(day, history: scores).value?.score)
            }
            if options.activity {
                add("steps", input?.steps)
                add("exercise_min", input?.exerciseMinutes)
                add("walk_run_km", input?.walkingRunningDistance.map { $0 / 1000 })
                add("active_kcal", input?.activeEnergy)
                add("strain", Strain.compute(day, history: scores, profile: profile).value?.strain)
            }
            if options.lifting {
                let group = workouts[day]
                add("lift_sessions", group.map { Double($0.count) })
                add("lift_sets", group.map { Double($0.reduce(0) { $0 + $1.setCount }) })
                let durations = (group ?? []).compactMap { session -> Double? in
                    guard let end = session.endedAt, end > session.startedAt else { return nil }
                    return end.timeIntervalSince(session.startedAt) / 60
                }
                add("lift_min", !durations.isEmpty && durations.count == group?.count ? durations.reduce(0, +) : nil)
            }
            if options.nutrition {
                let skip = prefs.partial(day) || prefs.dayStyles?[day.key] == .gentle
                if skip { partial += 1 }
                let totals = NutrientTotals(skip ? [] : (meals[day] ?? []).map(\.nutrients))
                for nutrient in [Nutrient.energy, .protein, .carbs, .fat, .fiber] {
                    add(nutrient == .energy ? "logged_kcal" : nutrient.rawValue + "_g",
                        totals.isComplete(nutrient) ? totals.total[nutrient] : nil)
                }
            }
            if options.weight { add("first_weight_kg", weights[day]) }
            rows.append(row)
        }

        func formatted(_ value: Double?) -> String {
            guard let value else { return "NA" }
            return String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
        }
        let recorded = rows.filter { $0.contains(where: { $0 != nil }) }.count
        populated = recorded
        var lines = ["FlowState | \(days.count) complete calendar days, oldest first. \(recorded == 1 ? "1 day" : "\(recorded) days") with selected data.",
                     "NA means unavailable or unlogged, never assumed zero or rest. Coverage may vary by source.",
                     "Summarize changes, coverage and uncertainty. Avoid diagnoses and causal claims."]
        if options.nights { lines.append("Sleep belongs to the wake day. RMSSD and SDNN are distinct. Recovery is an app estimate.") }
        if options.activity { lines.append("Strain is an app estimate. Activity may include logged lifting. Do not sum overlapping minutes.") }
        if options.lifting { lines.append("Lift sets exclude warmups. Minutes include rest. Missing logs do not imply inactivity.") }
        if options.nutrition {
            lines.append("Logged food only. \(partial) partial or Gentle days excluded. Missing nutrients blank that daily total.")
        }
        lines += ["", "metric,days_observed,mean_on_observed_days"]
        for index in columns.indices {
            let values = rows.compactMap { $0[index] }
            let mean: Double? = values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
            lines.append("\(columns[index]),\(values.count),\(formatted(mean))")
        }
        lines += ["", ([options.dates ? "date" : "day"] + columns).joined(separator: ",")]
        for (index, row) in rows.enumerated() {
            let key = options.dates ? days[index].key : String(index + 1)
            lines.append(([key] + row.map(formatted)).joined(separator: ","))
        }
        text = lines.joined(separator: "\n")
    }
}

extension ScreenData {
    func healthReport(_ options: HealthReport.Options, sync: HealthSync, today: Day) -> HealthReport? {
        read("Health trends") { context in
            var food: [FoodEntry] = []
            if options.nutrition {
                food = try FoodLog(context: context, calendar: .current).entries(endingOn: today.adding(days: -1), days: options.days)
            }
            let sessions: [LiftWorkout] = try options.lifting ? LiftLog(context: context).finished() : []
            let readings: [WeightReading] = try options.weight ? Self.weights(context) : []
            return HealthReport(options: options, today: today, history: sync.history, profile: sync.profile,
                                prefs: preferences, sessions: sessions, food: food, readings: readings)
        }
    }
}
