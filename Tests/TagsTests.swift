import SwiftData
import XCTest
@testable import FlowState

/// Night tags: what a tap stores, the automatic rules, the effects' medians and likely ranges, the
/// Last night card and the words on the Tags page.
@MainActor
final class TagsTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let morning = Day(year: 2026, month: 12, day: 8)
    private var evening: Day { morning.adding(days: -1, calendar: calendar) }
    /// Sleep began 23:00 the evening before the morning.
    private var bed: Date { TestCalendar.date(2026, 12, 7, 23) }

    // MARK: The stored night

    func testTappingTogglesAndAlcoholCountsDrinks() {
        var night = NightTags(day: morning, updatedAt: bed)
        night.toggle(TagName.alcohol)
        XCTAssertEqual(night.tapped, [TagName.alcohol])
        XCTAssertEqual(night.drinks, 1)
        night.setDrinks(0)
        XCTAssertEqual(night.drinks, 1, "at least one drink")
        night.setDrinks(99)
        XCTAssertEqual(night.drinks, TagName.maximumDrinks)
        night.toggle(TagName.travel)
        night.toggle(TagName.alcohol)
        XCTAssertEqual(night.tapped, [TagName.travel])
        XCTAssertNil(night.drinks, "the count goes with the tag")
        night.toggleDropped(TagName.lateMeal)
        XCTAssertEqual(night.dropped, [TagName.lateMeal])
        night.toggleDropped(TagName.lateMeal)
        night.toggle(TagName.travel)
        XCTAssertTrue(night.isEmpty)
    }

    func testATypedTagIsTrimmedAndNew() {
        XCTAssertEqual(TagName.cleaned("  Magnesium ", existing: []), "Magnesium")
        XCTAssertNil(TagName.cleaned("   ", existing: []))
        XCTAssertNil(TagName.cleaned("alcohol", existing: []), "already offered, in any case")
        XCTAssertNil(TagName.cleaned("late MEAL", existing: []))
        XCTAssertNil(TagName.cleaned("Hot room", existing: ["hot room"]))
        XCTAssertNil(TagName.cleaned("sick day", existing: []), "the words shown for Ill")
        XCTAssertEqual(TagName.shown(TagName.ill), "Sick day")
        XCTAssertEqual(TagName.shown(TagName.alcohol), TagName.alcohol)
        XCTAssertNil(TagName.cleaned("Other nights", existing: []), "the Tags page's own row")
        XCTAssertNil(TagName.cleaned(String(repeating: "a", count: TagName.maximumLength + 1), existing: []))
    }

    func testTheLogKeepsOneRecordANightAndRemovesAnEmptyOne() throws {
        // The container is kept for the whole test: its context stops working once it is freed.
        let container = try Persistence.makeContainer(inMemory: true)
        let log = TagLog(context: container.mainContext, calendar: calendar)
        let before = try log.change(morning, now: bed) { $0.toggle(TagName.stress) }
        XCTAssertNil(before)
        let second = try log.change(morning, now: bed) { $0.toggle(TagName.travel) }
        XCTAssertEqual(second?.tapped, [TagName.stress])
        XCTAssertEqual(try log.night(morning)?.tapped, [TagName.stress, TagName.travel])
        XCTAssertEqual(try log.all().count, 1)
        try log.restore(second, on: morning)
        XCTAssertEqual(try log.night(morning)?.tapped, [TagName.stress])
        try log.change(morning, now: bed) { $0.toggle(TagName.stress) }
        XCTAssertNil(try log.night(morning), "nothing left, no record")
        try log.change(evening, now: bed) { $0.toggle(TagName.stress) }
        XCTAssertEqual(Array(try log.nights(endingOn: morning, days: 2).keys), [evening])
        XCTAssertTrue(try log.nights(endingOn: morning, days: 1).isEmpty)
    }

    func testScreenDataUndoesATagAndKeepsYourOwnTags() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        let undo = try XCTUnwrap(data.changeTags(on: morning, now: bed) { $0.toggle(TagName.alcohol) })
        XCTAssertEqual(data.tagLogs(endingOn: morning, days: 1, calendar: calendar).tags[morning]?.drinks, 1)
        XCTAssertTrue(undo())
        XCTAssertNil(data.tagLogs(endingOn: morning, days: 1, calendar: calendar).tags[morning])

        XCTAssertEqual(data.addOwnTag(" Magnesium"), "Magnesium")
        XCTAssertNil(data.addOwnTag("magnesium"))
        XCTAssertEqual(data.preferences.ownTags, ["Magnesium"])
        let back = try XCTUnwrap(data.removeOwnTag("Magnesium"))
        XCTAssertEqual(data.preferences.ownTags, [])
        XCTAssertTrue(back())
        XCTAssertEqual(data.preferences.ownTags, ["Magnesium"])

        _ = data.changeTags(on: morning, now: bed) { $0.toggle("Magnesium") }
        let both = try XCTUnwrap(data.removeOwnTag("Magnesium", night: morning, now: bed))
        XCTAssertNil(data.tagLogs(endingOn: morning, days: 1, calendar: calendar).tags[morning], "the chip leaves the card")
        XCTAssertTrue(both())
        XCTAssertEqual(data.tagLogs(endingOn: morning, days: 1, calendar: calendar).tags[morning]?.tapped, ["Magnesium"])
        XCTAssertEqual(data.preferences.ownTags, ["Magnesium"])
    }

    func testTagsGoInTheBackup() throws {
        let source = try Persistence.makeContainer(inMemory: true)
        try TagLog(context: source.mainContext, calendar: calendar).change(morning, now: bed) { $0.toggle(TagName.alcohol) }
        let file = try Backup.export(source.mainContext, passphrase: "a long passphrase", iterations: 1_000, now: bed)
        let target = try Persistence.makeContainer(inMemory: true)
        _ = try Backup.restore(file, passphrase: "a long passphrase", into: target.mainContext)
        XCTAssertEqual(try TagLog(context: target.mainContext, calendar: calendar).night(morning)?.tapped, [TagName.alcohol])
    }

    // MARK: Automatic tags

    private func intake(_ hour: Int, _ minute: Int = 0, kcal: Double? = 300, caffeine: Double? = nil, day: Int = 7) -> AutoTags.Intake {
        AutoTags.Intake(time: TestCalendar.date(2026, 12, day, hour, minute), energy: kcal, caffeine: caffeine)
    }

    private func autoNight(bed: Date?, intake: [AutoTags.Intake] = [], foodLogged: Bool = true, workouts: [WorkoutRecord] = [],
                       resting: Bool = false) -> AutoTags.Night {
        AutoTags.Night(day: morning, bed: bed, intake: intake, foodLogged: foodLogged, workouts: workouts, resting: resting)
    }

    func testEachRuleCountsBackFromBed() {
        let workout = WorkoutRecord(activity: 50, start: TestCalendar.date(2026, 12, 7, 18), end: TestCalendar.date(2026, 12, 7, 19, 30),
                                    activeEnergy: 300, fromWatch: true)
        let found = AutoTags.find(autoNight(bed: bed, intake: [
            intake(15, 20, kcal: 2, caffeine: 95), intake(14, 50, kcal: 2, caffeine: 80), intake(20, 10), intake(21, 40, kcal: 120),
            intake(22, 30, kcal: 20),
        ], workouts: [workout]))
        XCTAssertEqual(found, [
            AutoTags.Found(name: TagName.lateCaffeine, time: TestCalendar.date(2026, 12, 7, 15, 20), caffeine: 95),
            AutoTags.Found(name: TagName.lateMeal, time: TestCalendar.date(2026, 12, 7, 21, 40)),
            AutoTags.Found(name: TagName.lateWorkout, time: TestCalendar.date(2026, 12, 7, 19, 30)),
        ], "caffeine at 14:50 is over 8 h before 23:00; 20 kcal at 22:30 is no meal")
    }

    func testRulesNeedABedtimeAndRestModeIsIll() {
        let quiet = autoNight(bed: nil, intake: [intake(22, kcal: 600, caffeine: 80)], resting: true)
        XCTAssertEqual(AutoTags.find(quiet), [AutoTags.Found(name: TagName.ill, time: nil)])
        XCTAssertFalse(AutoTags.counts(TagName.lateMeal, on: quiet))
        XCTAssertFalse(AutoTags.counts(TagName.lateWorkout, on: quiet))
        XCTAssertTrue(AutoTags.counts(TagName.alcohol, on: quiet))
        XCTAssertFalse(AutoTags.counts(TagName.lateCaffeine, on: autoNight(bed: bed, foodLogged: false)),
                       "without food logged, no late caffeine says nothing")
        XCTAssertTrue(AutoTags.counts(TagName.lateWorkout, on: autoNight(bed: bed, foodLogged: false)))
        XCTAssertTrue(AutoTags.find(autoNight(bed: bed, intake: [intake(23, 30, day: 7)])).isEmpty, "food after bed is not before it")
    }

    func testLogsBuildTheNightAndDroppedTagsLeaveIt() {
        let history = ScoreHistory([storedDay(morning, sleep: night(start: bed, asleepHours: 7))], calendar: calendar)
        var dropped = NightTags(day: morning, tapped: [TagName.stress], updatedAt: bed)
        dropped.toggleDropped(TagName.lateMeal)
        let logs = TagLogs(tags: [morning: dropped], intake: [evening: [intake(21)]], rest: [])
        let built = logs.night(morning, history: history)
        XCTAssertEqual(built.bed, bed)
        XCTAssertTrue(built.foodLogged)
        let tags = logs.onNight(morning, history: history)
        XCTAssertEqual(tags.found.map(\.name), [TagName.lateMeal])
        XCTAssertEqual(tags.effective, [TagName.stress])
        XCTAssertTrue(TagLogs(rest: [evening]).night(morning, history: history).resting)
    }

    private func mood(_ hour: Int, _ feeling: MoodLog.Feeling, kind: MoodLog.Kind = .momentary) -> MoodLog {
        MoodLog(time: TestCalendar.date(2026, 12, 7, hour), kind: kind, valence: Double(feeling.rawValue - 4) / 3, feeling: feeling, labels: [])
    }

    func testAnUnpleasantDayBeforeIsLowMood() throws {
        let history = ScoreHistory([storedDay(morning, sleep: night(start: bed, asleepHours: 7)),
                                    storedDay(evening, moods: [mood(21, .unpleasant, kind: .daily), mood(22, .pleasant)])], calendar: calendar)
        let built = TagLogs().night(morning, history: history)
        XCTAssertEqual(built.mood?.feeling, .unpleasant, "the day's mood speaks for it over a later moment")
        let found = AutoTags.find(built)
        XCTAssertEqual(found, [AutoTags.Found(name: TagName.lowMood, time: TestCalendar.date(2026, 12, 7, 21), feeling: .unpleasant)])
        XCTAssertEqual(LastNightTags.detail(try XCTUnwrap(found.first), calendar: calendar), "21:00 · unpleasant")
        XCTAssertTrue(AutoTags.counts(TagName.lowMood, on: built))

        let neutral = AutoTags.Night(day: morning, bed: bed, intake: [], foodLogged: false, workouts: [], resting: false, mood: mood(21, .neutral))
        XCTAssertTrue(AutoTags.find(neutral).isEmpty, "neutral is not low")
        XCTAssertTrue(AutoTags.counts(TagName.lowMood, on: neutral), "a logged mood counts against Low mood")
        XCTAssertFalse(AutoTags.counts(TagName.lowMood, on: autoNight(bed: bed)), "no mood logged says nothing")
        XCTAssertNil(TagLogs().night(morning, history: ScoreHistory([storedDay(evening)], calendar: calendar)).mood,
                     "a day stored before moods were read")
        XCTAssertEqual(MoodLog.deciding([mood(9, .pleasant), mood(20, .slightlyUnpleasant)])?.feeling, .slightlyUnpleasant,
                       "without a day's mood, the latest moment")
        XCTAssertTrue(mood(20, .slightlyUnpleasant).isLow)
        XCTAssertFalse(mood(20, .neutral).isLow)
        XCTAssertTrue(TagName.automatic.contains(TagName.lowMood))
        XCTAssertNil(TagName.cleaned("low MOOD", existing: []))
    }

    func testFiveMindfulMinutesTheDayBeforeIsMindful() throws {
        let history = ScoreHistory([storedDay(morning, sleep: night(start: bed, asleepHours: 7)), storedDay(evening, mindful: 14)],
                                   calendar: calendar)
        let built = TagLogs().night(morning, history: history)
        XCTAssertEqual(built.mindfulMinutes, 14)
        let found = AutoTags.find(built)
        XCTAssertEqual(found, [AutoTags.Found(name: TagName.mindful, time: nil, minutes: 14)])
        XCTAssertEqual(LastNightTags.detail(try XCTUnwrap(found.first), calendar: calendar), "14\u{00A0}min")
        XCTAssertTrue(AutoTags.counts(TagName.mindful, on: built))

        let breathe = AutoTags.Night(day: morning, bed: bed, intake: [], foodLogged: false, workouts: [], resting: false, mindfulMinutes: 4)
        XCTAssertTrue(AutoTags.find(breathe).isEmpty, "under 5 minutes is not Mindful")
        XCTAssertTrue(AutoTags.counts(TagName.mindful, on: breathe), "a read day counts against Mindful")
        let none = AutoTags.Night(day: morning, bed: nil, intake: [], foodLogged: false, workouts: [], resting: false, mindfulMinutes: 0)
        XCTAssertTrue(AutoTags.counts(TagName.mindful, on: none), "no session, no bedtime needed")
        XCTAssertFalse(AutoTags.counts(TagName.mindful, on: autoNight(bed: bed)), "a day stored before sessions were read says nothing")
        XCTAssertTrue(TagName.automatic.contains(TagName.mindful))
        XCTAssertNil(TagName.cleaned("mindful", existing: []))
    }

    func testAppleLabelsBecomeWords() {
        XCTAssertEqual(MoodLog.labelWord(1), "amazed")
        XCTAssertEqual(MoodLog.labelWord(7), "calm")
        XCTAssertEqual(MoodLog.labelWord(38), "satisfied")
        XCTAssertNil(MoodLog.labelWord(0))
        XCTAssertNil(MoodLog.labelWord(39), "a label added later is left out")
        XCTAssertEqual(MoodLog.Feeling.allCases.map(\.rawValue), Array(1...7))
    }

    // MARK: Effects

    private func nights(tagged: [Double], others: [Double], metric: TagEffect.Metric = .hrv, name: String = TagName.alcohol) -> [TagEffect.Night] {
        (tagged.map { ($0, true) } + others.map { ($0, false) }).enumerated().map { index, pair in
            TagEffect.Night(day: morning.adding(days: -index, calendar: calendar), tags: pair.1 ? [name] : [], skips: [],
                            values: [metric: pair.0])
        }
    }

    func testAClearDifferenceHasARangeOnOneSideOfZero() throws {
        let effect = TagEffect.effect(TagName.alcohol, nights(tagged: [50, 51, 52, 53, 54, 52], others: [57, 58, 59, 58, 60, 57, 58]))
        XCTAssertTrue(effect.isReady)
        XCTAssertEqual(effect.tagged, 6)
        XCTAssertEqual(effect.others, 7)
        let hrv = try XCTUnwrap(effect.differences.first)
        XCTAssertEqual(hrv.tagged, 52)
        XCTAssertEqual(hrv.others, 58)
        XCTAssertEqual(hrv.change, -6)
        XCTAssertTrue(hrv.isClear)
        XCTAssertLessThan(hrv.high, 0)
        XCTAssertLessThanOrEqual(hrv.low, hrv.change)
        XCTAssertEqual(effect, TagEffect.effect(TagName.alcohol, nights(tagged: [50, 51, 52, 53, 54, 52], others: [57, 58, 59, 58, 60, 57, 58])),
                       "the same reshuffles every time")
        XCTAssertEqual(TagWords.summary(effect), "HRV −6 ms")
        XCTAssertEqual(TagWords.sub(hrv).hasPrefix("52 against 58 ms · likely −"), true, TagWords.sub(hrv))
    }

    func testOverlappingNightsReadNoClearDifference() throws {
        let effect = TagEffect.effect(TagName.travel, nights(tagged: [40, 70, 55, 45, 65], others: [42, 68, 50, 60, 47, 63], name: TagName.travel))
        let hrv = try XCTUnwrap(effect.differences.first)
        XCTAssertFalse(hrv.isClear)
        XCTAssertLessThan(hrv.low, 0)
        XCTAssertGreaterThan(hrv.high, 0)
        XCTAssertEqual(TagWords.summary(effect), "No clear difference yet")
    }

    func testATagWaitsForFiveNightsEachSide() {
        let few = TagEffect.effect(TagName.travel, nights(tagged: [50, 52], others: [58, 57, 59, 60, 61, 56], name: TagName.travel))
        XCTAssertFalse(few.isReady)
        XCTAssertTrue(few.differences.isEmpty)
        XCTAssertEqual(TagWords.progress(few).title, "2 of 5 nights")
        XCTAssertEqual(TagWords.summary(few), "2 of 5 nights")
        let always = TagEffect.effect(TagName.stress, nights(tagged: [50, 52, 51, 53, 50, 49], others: [58, 57], name: TagName.stress))
        XCTAssertEqual(TagWords.progress(always).title, "2 of 5 other nights")
    }

    func testSkippedNightsAndNightsWithoutWatchDataDontCount() {
        var all = nights(tagged: [50, 51, 52, 53, 54], others: [57, 58, 59, 58, 60], name: TagName.lateMeal)
        all.append(TagEffect.Night(day: morning.adding(days: -20, calendar: calendar), tags: [], skips: [TagName.lateMeal], values: [.hrv: 99]))
        all.append(TagEffect.Night(day: morning.adding(days: -21, calendar: calendar), tags: [TagName.lateMeal], skips: [], values: [:]))
        let effect = TagEffect.effect(TagName.lateMeal, all)
        XCTAssertEqual(effect.tagged, 5)
        XCTAssertEqual(effect.others, 5)
        XCTAssertEqual(effect.otherHRV.count, 5)
    }

    func testReadyTagsComeFirst() {
        let ready = nights(tagged: [50, 51, 52, 53, 54], others: [57, 58, 59, 58, 60])
        let waiting = (0..<7).map { TagEffect.Night(day: morning.adding(days: -30 - $0, calendar: calendar), tags: $0 < 3 ? [TagName.travel] : [],
                                                    skips: [], values: [.hrv: 55]) }
        XCTAssertEqual(TagEffect.make(ready + waiting).map(\.name), [TagName.alcohol, TagName.travel])
    }

    func testQuantileInterpolates() throws {
        XCTAssertEqual(try XCTUnwrap(TagEffect.quantile([1, 2, 3, 4, 5], 0.1)), 1.4, accuracy: 1e-9)
        XCTAssertEqual(TagEffect.quantile([1, 2, 3, 4, 5], 0.5), 3)
        XCTAssertNil(TagEffect.quantile([], 0.5))
    }

    func testFoodAndMoodTagsSkipNightsWithoutTheirLogs() {
        let history = ScoreHistory([storedDay(morning, sleep: night(start: bed, asleepHours: 7))], calendar: calendar)
        let built = TagEffect.nights(today: morning, history: history, logs: TagLogs(), days: 1)
        XCTAssertEqual(built.first?.skips, [TagName.lateCaffeine, TagName.lateMeal, TagName.lowMood, TagName.mindful])
        XCTAssertEqual(built.first?.values[.asleep], 420)
    }

    func testTheDemoShowsAlcoholWithLowerHRV() throws {
        let now = TestCalendar.date(2026, 11, 29, 8)
        let today = Day(now, calendar: calendar)
        let container = try DemoData.makeContainer(today: today, now: now, calendar: calendar)
        let history = ScoreHistory(try SummaryStore(context: container.mainContext).recent(limit: ScoreHistory.span), calendar: calendar)
        let data = ScreenData(container: container, storeError: nil)
        let effects = TagEffect.make(TagEffect.nights(today: today, history: history,
                                                      logs: data.tagLogs(endingOn: today, days: TagEffect.days, calendar: calendar)))
        let alcohol = try XCTUnwrap(effects.first { $0.name == TagName.alcohol })
        XCTAssertTrue(alcohol.isReady)
        XCTAssertEqual(alcohol.tagged, 10)
        XCTAssertLessThan(try XCTUnwrap(alcohol.differences.first { $0.metric == .hrv }).change, 0)
        XCTAssertEqual(effects.first { $0.name == TagName.travel }?.tagged, 2)
        XCTAssertTrue(alcohol.companions?.companions.contains { $0.name == TagName.lateMeal } ?? false, "three of four Alcohol evenings had a late snack")
        let card = LastNightTags.make(day: today, logs: data.tagLogs(endingOn: today, days: 1, calendar: calendar), history: history, own: [])
        XCTAssertEqual(card.autos.map(\.name), [TagName.lateCaffeine, TagName.lateMeal, TagName.mindful])
        XCTAssertEqual(card.autos.last?.detail, "12\u{00A0}min", "yesterday's sit")
        let mindful = try XCTUnwrap(effects.first { $0.name == TagName.mindful })
        XCTAssertTrue(mindful.isReady, "a sit every fourth day gives Mindful nights to compare")
    }

    // MARK: The card and the words

    func testTheCardShowsAutomaticTagsAndChips() {
        let history = ScoreHistory([storedDay(morning, sleep: night(start: bed, asleepHours: 7))], calendar: calendar)
        var record = NightTags(day: morning, updatedAt: bed)
        record.toggle(TagName.alcohol)
        record.setDrinks(2)
        record.toggle("Sauna")
        record.toggleDropped(TagName.lateMeal)
        let logs = TagLogs(tags: [morning: record], intake: [evening: [intake(15, 20, kcal: 2, caffeine: 95), intake(21, 40)]])
        let card = LastNightTags.make(day: morning, logs: logs, history: history, own: ["Magnesium"])
        XCTAssertEqual(card.autos, [
            LastNightTags.Auto(name: TagName.lateCaffeine, detail: "15:20 · 95\u{00A0}mg", isDropped: false),
            LastNightTags.Auto(name: TagName.lateMeal, detail: "21:40", isDropped: true),
        ])
        XCTAssertEqual(card.chips.map(\.name), [TagName.alcohol, TagName.travel, TagName.stress, "Magnesium", "Sauna"],
                       "a tapped tag taken off the card still shows")
        XCTAssertEqual(card.chips.filter(\.isOn).map(\.name), [TagName.alcohol, "Sauna"])
        XCTAssertEqual(card.label(card.chips[0]), "Alcohol · 2")
        XCTAssertTrue(card.footer.contains("caffeine within 8 h of bed, food within 3 h"), card.footer)
        XCTAssertTrue(card.footer.hasSuffix("Hold a tag of your own to take it off the card."), card.footer)
        XCTAssertTrue(card.footer.contains("From Health: an unpleasant mood, or 5 min or more of mindful sessions, logged the day before."),
                      card.footer)
        XCTAssertEqual(TagWords.night([TagName.alcohol, TagName.lateMeal], drinks: 2, isToday: true), "Last night: Alcohol · 2, Late meal")
        XCTAssertNil(TagWords.night([], drinks: nil, isToday: false))
    }

    func testTheCardShowsUntilNoonWhileUntagged() {
        let untagged = LastNightTags(day: morning, autos: [], chips: [.init(name: TagName.stress, isOn: false, isOwn: false)], drinks: nil)
        let tagged = LastNightTags(day: morning, autos: [], chips: [.init(name: TagName.stress, isOn: true, isOwn: false)], drinks: nil)
        let eight = TestCalendar.date(2026, 12, 8, 8), noon = TestCalendar.date(2026, 12, 8, 12)
        XCTAssertTrue(LastNightTags.isShown(untagged, today: morning, now: eight, kept: false, calendar: calendar))
        XCTAssertFalse(LastNightTags.isShown(untagged, today: morning, now: noon, kept: false, calendar: calendar))
        XCTAssertFalse(LastNightTags.isShown(tagged, today: morning, now: eight, kept: false, calendar: calendar))
        XCTAssertTrue(LastNightTags.isShown(tagged, today: morning, now: eight, kept: true, calendar: calendar), "open after a tap")
        let later = morning.adding(days: 3, calendar: calendar)
        XCTAssertTrue(LastNightTags.isShown(tagged, today: later, now: noon, kept: false, calendar: calendar), "an earlier night, any time")
        XCTAssertFalse(LastNightTags.isShown(tagged, today: morning.adding(days: 90, calendar: calendar), now: noon, kept: false,
                                             calendar: calendar))
    }

    func testTheSpreadsheetListsTappedAndDroppedTags() throws {
        var night = NightTags(day: morning, updatedAt: bed)
        night.toggle(TagName.alcohol)
        night.setDrinks(2)
        night.toggle(TagName.travel)
        night.toggleDropped(TagName.lateMeal)
        let file = try XCTUnwrap(Spreadsheet.make(food: [], weights: [], measurements: [], workouts: [], tags: [night], length: .cm,
                                                  calendar: calendar).files.last)
        XCTAssertEqual(file.name, "tags.csv")
        XCTAssertEqual(file.rows, [["2026-12-08", "Alcohol", "tapped", "2"], ["2026-12-08", "Travel", "tapped", ""],
                                   ["2026-12-08", "Late meal", "dropped", ""]])
    }

    /// A night tagged at home is found, on the same morning, with the phone in Tokyo or Los Angeles.
    func testATaggedNightIsFoundFromAnotherTimeZone() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        try TagLog(context: container.mainContext, calendar: calendar).change(morning, now: bed) { $0.toggle(TagName.travel) }
        for zone in ["Asia/Tokyo", "America/Los_Angeles"] {
            var away = calendar
            away.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
            let log = TagLog(context: container.mainContext, calendar: away)
            XCTAssertEqual(try log.night(morning)?.tapped, [TagName.travel], zone)
            XCTAssertEqual(Array(try log.nights(endingOn: morning, days: 1).keys), [morning], zone)
        }
    }

    /// Siri turns a tag on, never off, and changes Alcohol's drinks.
    func testSiriTurnsATagOnAndNeverOff() {
        var night = NightTags(day: morning, updatedAt: bed)
        XCTAssertEqual(night.turnOn(TagName.travel), .tagged)
        XCTAssertEqual(night.turnOn(TagName.travel), .already)
        XCTAssertEqual(night.tapped, [TagName.travel])
        XCTAssertEqual(night.turnOn(TagName.alcohol, drinks: 2), .tagged)
        XCTAssertEqual(night.drinks, 2)
        XCTAssertEqual(night.turnOn(TagName.alcohol, drinks: 2), .already)
        XCTAssertEqual(night.turnOn(TagName.alcohol, drinks: 3), .drinks)
        XCTAssertEqual(night.drinks, 3)
        XCTAssertEqual(night.tapped, [TagName.travel, TagName.alcohol])
        XCTAssertEqual(TagName.tappable(own: ["Late screen", TagName.stress]), [TagName.alcohol, TagName.travel, TagName.stress, "Late screen"])
    }

    func testSiriTagsLastNightThroughScreenData() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        var change = NightTags.Change.already
        XCTAssertNotNil(data.changeTags(on: morning, now: bed) { change = $0.turnOn(TagName.alcohol, drinks: 2) })
        XCTAssertEqual(change, .tagged)
        XCTAssertEqual(data.tagLogs(endingOn: morning, days: 1, calendar: calendar).tags[morning]?.drinks, 2)
    }

    // MARK: Companions

    private func companionNight(_ index: Int, _ tags: Set<String>, weekend: Bool = false, skips: Set<String> = []) -> TagEffect.Night {
        TagEffect.Night(day: morning.adding(days: -index, calendar: calendar), tags: tags, skips: skips,
                        values: [.recovery: 50 + Double(index % 3), .hrv: 45], isWeekend: weekend)
    }

    func testACompanionShowsWhenItIsFarMoreCommonOnTheTagsNights() throws {
        var nights = (0..<10).map { companionNight($0, $0 < 6 ? [TagName.alcohol, TagName.lateMeal] : [TagName.alcohol], weekend: $0 == 0) }
        nights += (10..<20).map { companionNight($0, $0 < 12 ? [TagName.lateMeal] : [], skips: $0 == 19 ? [TagName.lateMeal] : []) }
        let companions = try XCTUnwrap(TagCompanions.make(TagName.alcohol, nights))
        XCTAssertEqual(companions.companions.map(\.name), [TagName.lateMeal])
        let meal = companions.companions[0]
        XCTAssertEqual([meal.withTag, meal.tagNights, meal.withOthers, meal.otherNights], [6, 10, 2, 9], "a night without food logged can't say")
        XCTAssertEqual(companions.alone.without, TagName.lateMeal)
        XCTAssertEqual(companions.alone.nights, 4)
        XCTAssertFalse(companions.alone.isReady)
        XCTAssertTrue(companions.alone.differences.isEmpty)
        XCTAssertEqual(TagWords.aloneSub(companions.alone, tag: TagName.alcohol), "1 more night to compare it on its own")
        XCTAssertEqual(TagWords.alone(TagName.alcohol, without: TagName.lateMeal), "Alcohol without late meal")
        XCTAssertEqual(TagWords.alone(TagName.alcohol, without: TagCompanions.weekend), "Alcohol, not on a Friday or Saturday")
        XCTAssertEqual(TagWords.companionLabel(meal, tag: TagName.alcohol), "Late meal: 6 of 10 Alcohol nights, 2 of 9 other nights")
        XCTAssertEqual(TagEffect.effect(TagName.alcohol, nights).companions, companions)
    }

    func testTheTagOnItsOwnIsComparedOnceItHasFiveNights() throws {
        var nights = (0..<12).map { companionNight($0, [TagName.alcohol], weekend: $0 < 7) }
        nights += (12..<24).map { companionNight($0, [], weekend: $0 == 12) }
        let companions = try XCTUnwrap(TagCompanions.make(TagName.alcohol, nights))
        XCTAssertEqual(companions.companions.map(\.name), [TagCompanions.weekend])
        XCTAssertEqual(companions.alone.nights, 5)
        XCTAssertTrue(companions.alone.isReady)
        XCTAssertEqual(companions.alone.differences.map(\.metric), [.recovery, .hrv])
        XCTAssertEqual(TagWords.aloneCount(companions.alone), "5 nights against 12 others")
    }

    func testNothingUnevenShowsNoCompanion() {
        let even = (0..<20).map { companionNight($0, $0 % 2 == 0 ? [TagName.travel, TagName.stress] : [TagName.stress]) }
        XCTAssertNil(TagCompanions.make(TagName.travel, even), "Stress is on every night, tagged or not")
        let few = (0..<20).map { companionNight($0, $0 < 4 ? [TagName.travel] : []) }
        XCTAssertNil(TagEffect.effect(TagName.travel, few).companions, "only once the tag is ready")
    }

    // MARK: The day after

    func testTheDayAfterCountsOnceItIsOverAndOnlyWithFood() throws {
        let profile = Profile()
        let yesterday = morning.adding(days: -1, calendar: calendar)
        let history = ScoreHistory([storedDay(yesterday, sleep: night(start: TestCalendar.date(2026, 12, 6, 23), asleepHours: 7)),
                                    storedDay(morning, sleep: night(start: bed, asleepHours: 7))], calendar: calendar)
        let logs = TagLogs(intake: [yesterday: [AutoTags.Intake(time: TestCalendar.date(2026, 12, 7, 13), energy: 700, caffeine: nil),
                                                AutoTags.Intake(time: TestCalendar.date(2026, 12, 7, 19), energy: 900, caffeine: nil)],
                                    morning: [AutoTags.Intake(time: TestCalendar.date(2026, 12, 8, 8), energy: 500, caffeine: nil)]])
        let after = TagEffect.nextDay(yesterday, today: morning, history: history, logs: logs, profile: profile)
        XCTAssertEqual(after[.nextEaten], 1_600)
        XCTAssertTrue(TagEffect.nextDay(morning, today: morning, history: history, logs: logs, profile: profile).isEmpty,
                      "today isn't over")
        XCTAssertNil(TagEffect.nextDay(yesterday, today: morning, history: history, logs: TagLogs(), profile: nil)[.nextEaten],
                     "no food logged, no calories")
        let built = TagEffect.nights(today: morning, history: history, logs: logs, profile: profile, days: 2)
        XCTAssertEqual(built.first?.values[.nextEaten], 1_600)
        XCTAssertEqual(built.first?.values[.asleep], 420)
    }

    func testTheDayAfterAloneDoesntCountANight() {
        var all = nights(tagged: [50, 51, 52, 53, 54], others: [57, 58, 59, 58, 60])
        all.append(TagEffect.Night(day: morning.adding(days: -30, calendar: calendar), tags: [TagName.alcohol], skips: [],
                                   values: [.nextEaten: 2_400]))
        let effect = TagEffect.effect(TagName.alcohol, all)
        XCTAssertEqual(effect.tagged, 5, "a night without Watch data stays out though its day after has food")
    }

    func testTheDayAfterReadsLikeTheNight() throws {
        let days = (0..<11).map { morning.adding(days: -$0, calendar: calendar) }
        let all = days.enumerated().map { index, day in
            let tagged = index < 5
            return TagEffect.Night(day: day, tags: tagged ? [TagName.lateMeal] : [], skips: [],
                                   values: [.hrv: 55, .nextEaten: (tagged ? 2_560 : 2_320) + Double(index % 3) * 10,
                                            .nextStrain: tagged ? 9.6 + Double(index % 2) * 0.2 : 11.0 + Double(index % 2) * 0.2])
        }
        let effect = TagEffect.effect(TagName.lateMeal, all)
        let eaten = try XCTUnwrap(effect.differences.first { $0.metric == .nextEaten })
        XCTAssertTrue(eaten.isClear)
        XCTAssertEqual(TagWords.change(eaten), "+240 kcal")
        XCTAssertEqual(TagWords.change(eaten, units: Units(energy: .kJ)), "+1,004 kJ")
        XCTAssertTrue(TagWords.sub(eaten).hasPrefix("2,570 against 2,330 kcal · likely +"), TagWords.sub(eaten))
        let strain = try XCTUnwrap(effect.differences.first { $0.metric == .nextStrain })
        XCTAssertEqual(TagWords.change(strain), "−1.5", "9.6 against 11.1")
        XCTAssertEqual(TagWords.name(strain.metric), "Next day's Strain")
        XCTAssertEqual(TagWords.summary(effect), "No clear difference yet", "Recovery's card names only the night")
    }
}
