import Foundation
import SwiftData
import SwiftUI

/// A launch mode for simulator screenshots in CI. Launched with `-FlowStateDemo YES`, a Debug
/// build opens an in-memory store seeded with synthetic days, food, weigh-ins, tape sessions and
/// lifts, and never touches HealthKit; `-FlowStateTab trends` picks the first tab,
/// `-FlowStateTrain lifts` the Train page, `-FlowStatePage run` a pushed page or sheet, `-FlowStateHour 8` Today's hour,
/// `-FlowStateScroll end` (or points, or a marker such as `burned`) how far down, and `-FlowStateEmpty YES` opens with no data,
/// as on a first launch. Release builds ignore them all, so the installed app has no demo path.
enum DemoMode {
    static var isOn: Bool {
        #if DEBUG
        return UserDefaults.standard.bool(forKey: "FlowStateDemo")
        #else
        return false
        #endif
    }

    /// The tab named by `-FlowStateTab`, in any case.
    static var tab: AppTab? {
        guard isOn, let name = UserDefaults.standard.string(forKey: "FlowStateTab")?.lowercased() else { return nil }
        return AppTab.allCases.first { $0.rawValue.lowercased() == name }
    }

    /// Whether `-FlowStateTrain lifts` asks Train to open on Lifts.
    static var opensLifts: Bool {
        isOn && UserDefaults.standard.string(forKey: "FlowStateTrain")?.lowercased() == "lifts"
    }

    /// Whether the demo opens on a running session, full screen, as starting one does.
    static var opensSession: Bool {
        opensLifts && ["session", "session-typing", "session-swap", "treadmill"].contains(page ?? "")
    }

    /// Whether `-FlowStateEmpty YES` asks for a store with nothing in it.
    static var isEmpty: Bool {
        isOn && UserDefaults.standard.bool(forKey: "FlowStateEmpty")
    }

    /// The page named by `-FlowStatePage`: settings, week (Today's streaks), month (the day picker),
    /// past (Today two days back), recovery, strain, sleep, run, split, weigh-ins,
    /// how (a tab page's explanation), check-in-how (Food's weekly check-in explained), waist-how
    /// (Body's waist to height explained), session-swap (a lift session's swap sheet),
    /// add-breakfast (the food sheet), add-two (with two foods just added), session (a lift session
    /// under way) or session-typing (with its load field open), lift-summary (a session's finish
    /// summary), treadmill (a treadmill session under way) or treadmill-done (today's, finished),
    /// cut (weight falling too fast) or cut-how (with what that means), reminder (Today's note) or
    /// reminder-sheet (what it opens), muscles (a lift session done today), reminder-stopped (automatic backup's note), backup (its setup)
    /// or backup-password (the second step), copy-day (an earlier day to copy),
    /// add-sentence (a meal typed into the food sheet) or add-question (with a word it doesn't know),
    /// add-usda (a search with USDA's foods),
    /// recipe (a dish's recipe) or portion (its portions), siri-food (a spoken meal's card),
    /// siri-card (the usual meal's card), usual.breakfast, weight or scan (as the icon's long press opens them),
    /// way-back (Today after a break from logging), lock (the Face ID cover), spreadsheet (Settings' export)
    /// meal-fill (the usual breakfast to fill in), tags (Trends' Tags page), problems (Settings' problem
    /// reports), problem-note (Today's note after a crash), whats-new (Today's row after an update) or
    /// whats-new-sheet (what it opens).
    static var page: String? {
        isOn ? UserDefaults.standard.string(forKey: "FlowStatePage")?.lowercased() : nil
    }

    /// Automatic backup as the page "settings" shows it: on, the last one at 8:41 today.
    static var autoBackup: AutoBackupState? {
        guard ["settings", "reminder-stopped"].contains(page) else { return nil }
        let last = Calendar.current.date(bySettingHour: 8, minute: 41, second: 0, of: .now)
        return AutoBackupState(place: "iCloud Drive", bookmark: Data(), last: last, bytes: 24_100_000, mark: nil,
                               failure: page == "reminder-stopped" ? AutoBackupFolder.Failure.gone.localizedDescription : nil)
    }

    /// The moment Today's words are made for: now, or today at `-FlowStateHour`.
    static var now: Date {
        guard isOn, let value = UserDefaults.standard.string(forKey: "FlowStateHour"), let hour = Int(value) else { return .now }
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: .now) ?? .now
    }

    /// The preferences the demo opens with: the defaults, or miles and kJ with `-FlowStateUnits mi-kJ`.
    static var preferences: Preferences {
        guard UserDefaults.standard.string(forKey: "FlowStateUnits")?.lowercased() == "mi-kj" else { return Preferences() }
        return Preferences(distanceUnit: .mi, energyUnit: .kJ)
    }

    enum Scroll: Equatable { case end, points(Double), marker(String) }

    /// How far `-FlowStateScroll` asks pages to scroll: "end", points from the top, or the name of
    /// a marker the page puts on a panel ("burned" on Food).
    static var scroll: Scroll? {
        guard isOn, let value = UserDefaults.standard.string(forKey: "FlowStateScroll")?.lowercased() else { return nil }
        return parseScroll(value)
    }

    static func parseScroll(_ value: String) -> Scroll {
        if value == "end" { return .end }
        return Double(value).map(Scroll.points) ?? .marker(value)
    }

    /// Scrolls a page to the marker `-FlowStateScroll` names, if it names one, and again once
    /// anything that loaded late has drawn.
    @MainActor static func scrollToMarker(_ proxy: ScrollViewProxy) async {
        guard case .marker(let name) = scroll else { return }
        for _ in 0..<3 {
            try? await Task.sleep(for: .seconds(1))
            if Task.isCancelled { return }
            proxy.scrollTo(name, anchor: .top)
        }
    }

    /// The marker Lifts puts after its last row: a list scrolls to a row, not a position.
    static let end = "demo-end"

    /// Scrolls to the marker, and again once anything that loaded late has drawn.
    @MainActor static func scrollToEnd(_ proxy: ScrollViewProxy) async {
        proxy.scrollTo(end, anchor: .bottom)
        try? await Task.sleep(for: .seconds(1))
        proxy.scrollTo(end, anchor: .bottom)
    }

    static let profile = Profile(birthday: Day(year: 1994, month: 6, day: 12), sex: .male, heightCentimeters: 178)
}

/// The synthetic data a demo launch opens with: deterministic, smooth waves, so every
/// screenshot run shows the same pages.
@MainActor
enum DemoData {
    static let days = 120

    static func makeContainer(today: Day = Day(.now), now: Date = .now, calendar: Calendar = .current) throws -> ModelContainer {
        let container = try Persistence.makeContainer(inMemory: true)
        if !DemoMode.isEmpty { try seed(container.mainContext, today: today, now: now, calendar: calendar) }
        if DemoMode.page?.hasPrefix("session") == true { try startSession(container.mainContext, now: now) }
        if DemoMode.page == "muscles" { try finishSession(container.mainContext, now: now) }
        if DemoMode.page == "lift-summary" || DemoMode.page == "lift-share" { try fullSession(container.mainContext, now: now) }
        if DemoMode.page == "treadmill" { try startTreadmill(container.mainContext, now: now) }
        try DemoMode.preferences.save(container.mainContext)
        return container
    }

    /// A session under way: its first exercise warmed up and two sets in.
    static func startSession(_ context: ModelContext, now: Date) throws {
        let lifts = LiftLog(context: context)
        var workout = try lifts.start(split: lifts.splits().first, at: now.addingTimeInterval(-9 * 60))
        guard let first = workout.exercises.first else { return }
        try workout.addSet(to: first.id, reps: 10, load: 45, at: now.addingTimeInterval(-8 * 60), warmUp: true)
        let set = try workout.addSet(to: first.id, reps: 8, load: 85, at: now.addingTimeInterval(-6 * 60))
        try workout.setRepsLeft(2, of: set.id, in: first.id)
        try workout.addSet(to: first.id, reps: 8, load: 85, at: now.addingTimeInterval(-2 * 60))
        try lifts.save(workout)
    }

    /// A session nearly done: four sets of each exercise over 48 minutes.
    static func fullSession(_ context: ModelContext, now: Date) throws {
        let lifts = LiftLog(context: context)
        let start = now.addingTimeInterval(-50 * 60)
        var workout = try lifts.start(split: lifts.splits().first, at: start)
        var time = start
        for exercise in workout.exercises {
            for reps in [8, 8, 8, 7] {
                time.addTimeInterval(180)
                try workout.addSet(to: exercise.id, reps: reps, load: load(exercise.name, back: 0), at: time)
            }
        }
        try lifts.save(workout)
    }

    /// A treadmill walk 22 minutes in: 10 minutes flat, then 5% incline.
    static func startTreadmill(_ context: ModelContext, now: Date) throws {
        let log = TreadmillLog(context: context)
        var walk = try log.start(at: now.addingTimeInterval(-22 * 60))
        walk.set(at: now.addingTimeInterval(-12 * 60)) { $0.grade = 5 }
        try log.save(walk)
    }

    /// A finished treadmill walk starting at `start`: 10 minutes flat, then 20 at 3.3 mph and `grade`.
    private static func treadmill(_ log: TreadmillLog, at start: Date, grade: Double) throws {
        var walk = TreadmillSession.start(at: start)
        walk.set(at: start.addingTimeInterval(10 * 60)) {
            $0.grade = grade
            $0.speed = 3.3 * Treadmill.metresPerSecondPerMph
        }
        walk.endedAt = start.addingTimeInterval(30 * 60)
        try log.save(walk)
    }

    private static let loads: [String: Double] = ["Bench press": 70, "Overhead press": 95, "Incline dumbbell press": 50, "Triceps pushdown": 60,
                                                    "Deadlift": 115, "Pull-up": 15, "Barbell row": 60, "Dumbbell curl": 30,
                                                    "Machine chest press": 140, "Cable fly": 30]

    /// The load of an exercise `back` days ago, creeping up over eight weeks.
    private static func load(_ name: String, back: Int) -> Double {
        ((loads[name] ?? 20) * (1 + Double(54 - back) * 0.004) / 2.5).rounded() * 2.5
    }

    /// Today's session, finished an hour ago, so this week has sets whatever its day.
    static func finishSession(_ context: ModelContext, now: Date) throws {
        let lifts = LiftLog(context: context)
        let start = now.addingTimeInterval(-2 * 3_600)
        var workout = try lifts.start(split: lifts.splits().first, at: start)
        for exercise in workout.exercises {
            for reps in [8, 8, 7] { try workout.addSet(to: exercise.id, reps: reps, load: load(exercise.name, back: 0), at: start) }
        }
        try lifts.finish(workout, at: start.addingTimeInterval(3_600))
    }

    static func seed(_ context: ModelContext, today: Day, now: Date, calendar: Calendar) throws {
        let summaries = SummaryStore(context: context)
        for back in 0..<days {
            let day = today.adding(days: -back, calendar: calendar)
            try summaries.save(inputs(day, back: back, now: now, calendar: calendar), now: now)
        }

        let food = FoodLog(context: context, calendar: calendar)
        try food.setGoal(Nutrients(energy: 2_700, protein: 180, carbs: 300, fat: 85, fiber: 30),
                         from: today.adding(days: -60, calendar: calendar))
        let foods = try menu.map { item in
            let saved = Food(name: item.name, unit: item.unit, nutrientsPerBase: item.nutrients, createdAt: now)
            try food.save(saved)
            return saved
        }
        for (name, items) in [("Salmon and rice", [(5, 180.0), (3, 180.0)]), ("Chicken bowl", [(2, 220.0), (3, 150.0)])] {
            try food.save(SavedMeal(id: UUID(), name: name, slot: .dinner,
                                    items: items.map { SavedMeal.Item(foodID: foods[$0.0].id, amount: $0.1) }, createdAt: now))
        }
        // A pot cooked the evening before, one portion of it gone.
        var chili = Recipe(id: UUID(), foodID: UUID(), name: "Chili", ingredients: [(8, 500.0), (9, 240.0), (10, 400.0), (11, 15.0)].map {
            Recipe.Ingredient(foods[$0.0], amount: $0.1)
        }, portions: 4, cookedAt: today.adding(days: -1, calendar: calendar).start(calendar: calendar).addingTimeInterval(18.5 * 3_600), taken: 1)
        chili.withPot = 1_940
        chili.pot = 820
        try RecipeLog(context: context).save(chili)
        // About 2,630 kcal a day: with the weight falling 0.23 kg a week that learns about 2,850 burned,
        // close to what the synthetic Watch days add up to, so the Food page's match stays small.
        for back in 0..<35 {
            let day = today.adding(days: -back, calendar: calendar)
            let meals: [(Int, Double, MealSlot, Int)] = [(0, 110, .breakfast, 8), (1, 250, .breakfast, 8), (2, 250, .lunch, 13),
                                                          (3, 280, .lunch, 13), (5, 230, .dinner, 19), (3, 250, .dinner, 19),
                                                          (4, 1, .snack, 16), (6, 60, .snack, 16), (12, 240, .breakfast, 8),
                                                          (12, 240, .lunch, 13)]
            for (index, (item, amount, slot, hour)) in meals.enumerated() {
                let eatenAt = day.start(calendar: calendar).addingTimeInterval(Double(hour) * 3_600)
                // Today stops at lunch, so the day reads as part-way through.
                guard eatenAt <= now, back > 0 || hour <= 13 else { continue }
                let scale = 1 + 0.08 * sin(Double(back * 3 + index))
                _ = try food.log(foods[item], amount: (amount * scale).rounded(), slot: slot, on: day, now: eatenAt)
            }
        }

        let body = BodyLog(context: context, calendar: calendar)
        let fall = DemoMode.page?.hasPrefix("cut") == true ? 0.12 : 0.033
        for back in stride(from: 89, through: 0, by: -2) {
            let day = today.adding(days: -back, calendar: calendar)
            let kilograms = 78.2 + Double(back) * fall + 0.35 * sin(Double(back) * 1.3)
            try body.logWeight((kilograms * 10).rounded() / 10, .kg, at: day.start(calendar: calendar).addingTimeInterval(7 * 3_600))
        }
        // A smart scale's weights in Apple Health on the days between, the last two weeks.
        try HealthWeightStore(context: context).replace(with: stride(from: 14, through: 2, by: -2).map { back in
            let day = today.adding(days: -back, calendar: calendar)
            let kilograms = 78.2 + Double(back) * fall + 0.35 * sin(Double(back) * 1.3)
            return HealthWeight(id: UUID(), measuredAt: day.start(calendar: calendar).addingTimeInterval(6.75 * 3_600),
                                kilograms: (kilograms * 100).rounded() / 100, source: "Smart scale")
        })
        try body.setPhase(.cut, from: today.adding(days: -84, calendar: calendar), targetKilograms: 77, ratePerWeek: -0.25,
                          endDay: today.adding(days: 63, calendar: calendar))
        for (back, shrink) in [(56, 1.0), (28, 0.6), (0, 0.0)] {
            let day = today.adding(days: -back, calendar: calendar)
            let inches: [BodySite: Double] = [.waistNavel: 33.8 + shrink, .lowerBelly: 35.1 + shrink, .hips: 39.4 + shrink * 0.5,
                                              .neck: 15.2, .chest: 40.1 + shrink * 0.3, .shoulders: 47.0, .upperArmRight: 13.6,
                                              .thighRight: 22.9 + shrink * 0.4]
            try body.save(BodyMeasurement(day: day, recordedAt: day.start(calendar: calendar).addingTimeInterval(7.5 * 3_600), inches: inches))
        }

        // A push/pull split on the strength days the synthetic workouts already hold, loads
        // creeping up over eight weeks.
        let lifts = LiftLog(context: context)
        let push = LiftSplit(name: "Push", exercises: [
            .init(name: "Bench press", loadMode: .platesPerSide, repRange: RepRange(low: 8, high: 10)), .init(name: "Overhead press", loadMode: .total),
            .init(name: "Incline dumbbell press", loadMode: .perHand), .init(name: "Triceps pushdown", loadMode: .stack),
        ], createdAt: now)
        let pull = LiftSplit(name: "Pull", exercises: [
            .init(name: "Deadlift", loadMode: .platesPerSide), .init(name: "Pull-up", loadMode: .addedWeight),
            .init(name: "Barbell row", loadMode: .platesPerSide), .init(name: "Dumbbell curl", loadMode: .perHand),
        ], createdAt: now)
        try lifts.save(push)
        try lifts.save(pull)
        for back in stride(from: 54, through: 2, by: -4) {
            let split = (back / 4).isMultiple(of: 2) ? pull : push
            let start = today.adding(days: -back, calendar: calendar).start(calendar: calendar).addingTimeInterval(17.5 * 3_600)
            var workout = LiftWorkout(split: split, startedAt: start)
            var time = start
            for exercise in workout.exercises {
                let lifted = load(exercise.name, back: back)
                for reps in [8, 8, 7] {
                    time.addTimeInterval(150)
                    try workout.addSet(to: exercise.id, reps: reps, load: lifted, at: time)
                }
            }
            // Older push days had two more chest exercises, which a swap offers.
            if split.id == push.id, back >= 30 {
                for name in ["Machine chest press", "Cable fly"] {
                    let id = try workout.addExercise(name, loadMode: .stack)
                    for reps in [10, 10] {
                        time.addTimeInterval(120)
                        try workout.addSet(to: id, reps: reps, load: load(name, back: back), at: time)
                    }
                }
            }
            try lifts.finish(workout, at: time.addingTimeInterval(60))
        }
        try lifts.setNote("Bench at 3, grip one finger out from the rings", for: "Bench press", now: now)

        // Treadmill walks: every third morning for four weeks, and today at 15:30 once it is over,
        // clear of the 17:30 Watch workout.
        let treadmill = TreadmillLog(context: context)
        for back in stride(from: 27, through: 3, by: -3) {
            let start = today.adding(days: -back, calendar: calendar).start(calendar: calendar).addingTimeInterval(6.5 * 3_600)
            try self.treadmill(treadmill, at: start, grade: back.isMultiple(of: 2) ? 8 : 5)
        }
        let afternoon = today.start(calendar: calendar).addingTimeInterval(15.5 * 3_600)
        if afternoon.addingTimeInterval(30 * 60) <= now { try self.treadmill(treadmill, at: afternoon, grade: 5) }
        try seedTags(context, today: today, now: now, calendar: calendar)
    }

    /// Five sleep cycles that add up to the night's stage totals: deep sleep early, REM late, and a
    /// waking after each of the first `awakenings` cycles.
    private static func phases(from start: Date, asleep: Double, awake: Double, awakenings: Int) -> [SleepNight.Phase] {
        let deep = [5.0, 4, 3, 1, 1], rem = [1.0, 2, 3, 4, 5]
        var time = start
        var phases: [SleepNight.Phase] = []
        func add(_ stage: SleepSegment.Stage, _ seconds: Double) {
            let end = time.addingTimeInterval(seconds)
            phases.append(.init(start: time, end: end, stage: stage))
            time = end
        }
        for cycle in deep.indices {
            let core = asleep * 0.61 / Double(deep.count)
            add(.core, core * 0.6)
            add(.deep, asleep * 0.16 * deep[cycle] / deep.reduce(0, +))
            add(.core, core * 0.4)
            add(.rem, asleep * 0.23 * rem[cycle] / rem.reduce(0, +))
            if cycle < min(awakenings, deep.count - 1) { add(.awake, awake / Double(min(awakenings, deep.count - 1))) }
        }
        return phases
    }

    /// One synthetic day: a night ending that morning, HRV and heart rates on slow waves, steps,
    /// energy, waking heart rate by the minute and a run or strength workout every other day. Today stops at `now`.
    static func inputs(_ day: Day, back: Int, now: Date, calendar: Calendar) -> DailyInputs {
        let start = day.start(calendar: calendar)
        let wave = sin(Double(back) * 0.7)
        let slow = cos(Double(back) * 0.23)
        let asleep = (7.1 + 0.6 * wave + 0.3 * slow) * 3_600
        let awake = (18 + 8 * slow) * 60
        let bedtime = start.addingTimeInterval(-(80 + 25 * wave) * 60)
        let night = SleepNight(start: bedtime, end: bedtime.addingTimeInterval(asleep + awake), asleepSeconds: asleep, awakeSeconds: awake,
                               stageSeconds: [SleepSegment.Stage.deep.rawValue: asleep * 0.16, SleepSegment.Stage.rem.rawValue: asleep * 0.23,
                                              SleepSegment.Stage.core.rawValue: asleep * 0.61, SleepSegment.Stage.awake.rawValue: awake],
                               interruptions: 2 + back % 3, fromWatch: true,
                               phases: phases(from: bedtime, asleep: asleep, awake: awake, awakenings: 2 + back % 3))

        let elapsed = min(now.timeIntervalSince(start), 86_400)
        let fraction = max(0, elapsed - 7 * 3_600) / (16 * 3_600)
        let trains = back % 2 == 0
        let workoutStart = start.addingTimeInterval(17.5 * 3_600)
        let workoutMinutes = 40 + 15 * (back % 3)
        let isRun = back % 4 == 0
        // Slower in the past, so the pace trend falls.
        let runMetres = Double(workoutMinutes) * 60 / (345 + 0.5 * Double(back) + 6 * wave) * 1_000
        let workout = WorkoutRecord(activity: isRun ? WorkoutRecord.running : strength, start: workoutStart,
                                    end: workoutStart.addingTimeInterval(Double(workoutMinutes) * 60),
                                    activeEnergy: Double(workoutMinutes) * 8.5, fromWatch: true,
                                    distance: isRun ? runMetres : nil, elevationGain: isRun ? 32 + 14 * slow : nil,
                                    maxHeartRate: 162 + 6 * wave)
        let workoutRange = 1_050..<(1_050 + workoutMinutes)
        let lastMinute = Int(elapsed / 60)
        let waking = stride(from: 7 * 60, to: min(23 * 60, lastMinute), by: 1).map { minute in
            let bpm = trains && workoutRange.contains(minute) ? workoutBPM(Double(minute))
                : 72 + 9 * sin(Double(minute) / 37) + 6 * wave
            return HeartRateMinute(minute: minute, bpm: bpm)
        }
        let steps = (8_200 + 2_600 * wave - 900 * slow) * min(1, fraction)
        let hasWorkout = trains && workoutStart.addingTimeInterval(Double(workoutMinutes) * 60) <= now

        return DailyInputs(
            day: day, sleep: night, napCount: 0, napSeconds: 0,
            overnightRMSSD: 46 + 7 * slow - 5 * wave, rmssdSeriesCount: 34, overnightSDNN: nil, restingHeartRate: 55 + 2 * wave,
            sleepingHeartRate: 51 + 3 * wave - 2 * slow, respiratoryRate: 14.6 + 0.4 * wave,
            // Last night ran warm, so Recovery's vitals show one outside its range.
            wristTemperature: 35.4 + 0.15 * wave + (back == 0 ? 0.5 : 0),
            oxygenSaturation: 96.5 + 0.8 * slow, steps: steps.rounded(),
            walkingRunningDistance: steps * 0.74 + (hasWorkout && isRun ? runMetres : 0),
            activeEnergy: (430 + 120 * wave + (hasWorkout ? Double(workoutMinutes) * 8.5 : 0)) * min(1, fraction),
            basalEnergy: 1_760 * min(1, elapsed / 86_400), exerciseMinutes: hasWorkout ? Double(workoutMinutes) : 12,
            heartRateSampleCount: waking.count, meanHeartRate: nil, maxHeartRate: hasWorkout ? 162 + 6 * wave : nil,
            wakingHeartRate: waking, workouts: hasWorkout ? [workout] : [],
            daylightMinutes: ((38 + 18 * slow + 9 * wave) * min(1, fraction)).rounded(),
            breathingDisturbances: ((3.8 + 0.9 * wave + 0.4 * slow) * 10).rounded() / 10, moods: moods(day, back: back, now: now, calendar: calendar)
        )
    }

    /// `HKWorkoutActivityType.traditionalStrengthTraining`.
    private static let strength: UInt = 50

    private static func workoutBPM(_ minute: Double) -> Double { 138 + 14 * sin(minute / 6) }

    static func newestRun(_ history: [DailyInputs]) -> WorkoutRef? {
        history.filter { $0.workouts.contains(where: \.isRun) }.max { $0.day < $1.day }.flatMap { day in
            day.workouts.last(where: \.isRun).map { WorkoutRef(day: day.day, record: $0) }
        }
    }

    /// Heart rate every 3 minutes through a night: settling to a low about 60% of the way in,
    /// a little higher in REM bursts, rising towards waking.
    static func nightHeart(_ window: DateInterval) -> [HeartRateSample] {
        let span = window.duration
        guard span > 0 else { return [] }
        return stride(from: 60.0, to: span, by: 180).map { offset in
            let share = offset / span
            let rem = sin(share * 4 * .pi) > 0.85 ? 4.0 : 0
            let bpm = 49 + 14 * pow((share - 0.6) / 0.6, 2) + rem + 0.8 * sin(offset / 400)
            return HeartRateSample(time: window.start.addingTimeInterval(offset), bpm: bpm.rounded())
        }
    }

    /// Heart rate every 30 seconds through a lift session: bursts in sets, falling in rests.
    static func liftHeart(_ interval: DateInterval) -> [HeartRateSample] {
        stride(from: 0.0, to: interval.duration, by: 30).map { offset in
            let inSet = offset.truncatingRemainder(dividingBy: 180) < 50
            let bpm = (inSet ? 138 : 108) + 10 * sin(offset / 900) + (inSet ? 8 * offset.truncatingRemainder(dividingBy: 180) / 50 : 0)
            return HeartRateSample(time: interval.start.addingTimeInterval(offset), bpm: bpm.rounded())
        }
    }

    /// The samples Health would hold for a synthetic workout: heart rate and, for a run, distance
    /// with a varying pace and a loop out at sea on the equator.
    static func detail(_ record: WorkoutRecord) -> WorkoutDetail {
        let seconds = record.end.timeIntervalSince(record.start)
        let steps = Int(seconds / 10)
        guard steps > 0 else { return WorkoutDetail() }
        let shares = (0...steps).map { Double($0) / Double(steps) }
        func time(_ share: Double) -> Date { record.start.addingTimeInterval(share * seconds) }
        // A workout starts at 17:30, minute 1,050, as in the day's own heart rate.
        let heartRate = shares.map { HeartRateSample(time: time($0), bpm: workoutBPM(1_050 + $0 * seconds / 60)) }
        guard let metres = record.distance else { return WorkoutDetail(heartRate: heartRate) }
        return WorkoutDetail(
            distance: shares.map { DistancePoint(time: time($0), metres: metres * ($0 + 0.008 * sin($0 * 6 * .pi))) },
            heartRate: heartRate,
            route: shares.map { share in
                let turn = share * 2 * .pi
                let radius = 0.011 * (1 + 0.18 * sin(3 * turn) + 0.08 * cos(5 * turn))
                // Two hills, about a quarter and two thirds of the way round.
                let height = 12 + 14 * exp(-pow((share - 0.27) / 0.09, 2)) + 10 * exp(-pow((share - 0.69) / 0.08, 2))
                return RoutePoint(latitude: radius * sin(turn), longitude: -20 + 1.5 * radius * cos(turn), time: time(share), altitude: height)
            },
            steps: (seconds / 60 * 168).rounded(),
            effort: WorkoutEffort(value: 7, isEstimate: false),
            recovery: 26
        )
    }

    private static let menu: [(name: String, unit: FoodUnit, nutrients: Nutrients)] = [
        ("Rolled oats", .gram, Nutrients(energy: 379, protein: 13, carbs: 68, fat: 6.5, fiber: 10)),
        ("Greek yogurt 2%", .gram, Nutrients(energy: 73, protein: 10, carbs: 3.9, fat: 2, fiber: 0)),
        ("Chicken breast, grilled", .gram, Nutrients(energy: 165, protein: 31, carbs: 0, fat: 3.6, fiber: 0)),
        ("Basmati rice, cooked", .gram, Nutrients(energy: 130, protein: 2.7, carbs: 28, fat: 0.3, fiber: 0.4)),
        ("Banana", .piece, Nutrients(energy: 105, protein: 1.3, carbs: 27, fat: 0.4, fiber: 3.1)),
        ("Salmon fillet", .gram, Nutrients(energy: 208, protein: 20, carbs: 0, fat: 13, fiber: 0)),
        ("Almonds", .gram, Nutrients(energy: 579, protein: 21, carbs: 22, fat: 50, fiber: 12.5)),
        ("Eggs", .piece, Nutrients(energy: 72, protein: 6.3, carbs: 0.4, fat: 4.8, fiber: 0)),
        ("Beef mince 5%", .gram, Nutrients(energy: 124, protein: 21.4, carbs: 0, fat: 4.3, fiber: 0)),
        ("Kidney beans, drained", .gram, Nutrients(energy: 110, protein: 7.1, carbs: 14, fat: 0.6, fiber: 7)),
        ("Chopped tomatoes", .gram, Nutrients(energy: 22, protein: 1.2, carbs: 3.6, fat: 0.1, fiber: 0.9)),
        ("Olive oil", .gram, Nutrients(energy: 884, protein: 0, carbs: 0, fat: 100, fiber: 0)),
        ("Coffee, brewed", .milliliter, Nutrients(energy: 1, protein: 0.1, carbs: 0, fat: 0, fiber: 0, caffeine: 40)),
    ]
}

extension DemoData {
    /// A year of synthetic Watch readings for the Fitness page: cardio fitness about weekly, rising
    /// from 42 to about 44.5, and heart-rate recovery after about three workouts a week.
    static func fitness(now: Date) -> FitnessReader.Readings {
        let day = 86_400.0
        let vo2 = stride(from: 364, through: 2, by: -7).map { back -> FitnessPoint in
            let progress = 1 - Double(back) / 364
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day),
                                value: ((42 + 2.5 * progress + 0.4 * sin(Double(back) / 9)) * 10).rounded() / 10)
        }
        let recovery = stride(from: 360, through: 1, by: -2).compactMap { back -> FitnessPoint? in
            guard back % 7 != 0 else { return nil }
            let progress = 1 - Double(back) / 360
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day + 18 * 3_600),
                                value: (23 + 4 * progress + 2.5 * sin(Double(back) * 1.7)).rounded())
        }
        let walking = stride(from: 364, through: 1, by: -1).compactMap { back -> FitnessPoint? in
            guard back % 9 != 0 else { return nil }
            let progress = 1 - Double(back) / 364
            return FitnessPoint(date: now.addingTimeInterval(-Double(back) * day + 20 * 3_600),
                                value: (103 - 5 * progress + 1.8 * sin(Double(back) * 1.3) + 0.8 * sin(Double(back) * 0.4)).rounded())
        }
        return FitnessReader.Readings(vo2Max: vo2, recovery: recovery, walking: walking)
    }
}
