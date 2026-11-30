import XCTest
@testable import FlowState

final class SettingsTests: XCTestCase {
    private let calendar = TestCalendar.utc
    private let locale = Locale(identifier: "en_US")

    private func reading(_ kilograms: Double, _ day: Int, unit: MassUnit = .kg) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, 7)
        return WeightReading(id: UUID(), day: Day(date, calendar: calendar), kilograms: kilograms, enteredUnit: unit,
                             measuredAt: date, revision: 1, healthRevision: nil)
    }

    // MARK: Preferences

    func testVibrationIsOnUntilTurnedOff() throws {
        let name = "haptics-tests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertTrue(Haptics.isOn(defaults))
        defaults.set(false, forKey: Haptics.key)
        XCTAssertFalse(Haptics.isOn(defaults))
    }

    func testNewPreferencesDefault() {
        let preferences = Preferences()
        XCTAssertTrue(preferences.writesFood)
        XCTAssertTrue(preferences.writesWeight)
        XCTAssertNil(preferences.massUnit)
        XCTAssertEqual(preferences.length, .inch)
        XCTAssertEqual(preferences.units, Units(distance: .km, energy: .kcal))
    }

    func testWeightUnitReadsOnlyKnownUnits() {
        XCTAssertEqual(Preferences(weightUnit: "lb").massUnit, .lb)
        XCTAssertEqual(Preferences(weightUnit: "kg").massUnit, .kg)
        XCTAssertNil(Preferences(weightUnit: "stone").massUnit)
    }

    func testLengthUnitConverts() {
        XCTAssertEqual(Preferences.LengthUnit.cm.value(fromInches: 10), 25.4, accuracy: 1e-9)
        XCTAssertEqual(Preferences.LengthUnit.cm.inches(25.4), 10, accuracy: 1e-9)
        XCTAssertEqual(Preferences.LengthUnit.inch.value(fromInches: 10), 10)
        XCTAssertEqual(Preferences.LengthUnit.inch.inches(10), 10)
    }

    func testDistanceAndEnergyUnitsConvert() {
        XCTAssertEqual(Preferences.EnergyUnit.kJ.value(fromKilocalories: 100), 418.4, accuracy: 1e-9)
        XCTAssertEqual(Preferences.EnergyUnit.kJ.kilocalories(418.4), 100, accuracy: 1e-9)
        XCTAssertEqual(Preferences.EnergyUnit.kcal.value(fromKilocalories: 100), 100)
        XCTAssertEqual(Preferences.EnergyUnit.kcal.kilocalories(100), 100)
        XCTAssertEqual(Preferences.DistanceUnit.km.metres, 1_000)
        XCTAssertEqual(Preferences.DistanceUnit.mi.metres, 1_609.344)
        XCTAssertEqual(Units().pace(perKilometre: 300), 300)
        XCTAssertEqual(Units(distance: .mi).pace(perKilometre: 300), 482.8032, accuracy: 1e-9)
    }

    // MARK: Units on Body

    func testChosenWeightUnitOverridesTheLatestWeighIn() {
        let readings = [reading(80, 1), reading(80, 2, unit: .lb)]
        XCTAssertEqual(BodyProgress.displayUnit(readings), .lb)
        XCTAssertEqual(BodyProgress.displayUnit(readings, preferred: .kg), .kg)
        XCTAssertEqual(BodyProgress.displayUnit([], preferred: .lb), .lb)
    }

    func testWeighInsShowEveryWeightInTheChosenUnit() {
        let readings = [reading(80, 23, unit: .lb), reading(81, 24)]
        let asWeighed = BodyModel.weighIns(readings, today: Day(year: 2026, month: 11, day: 29), weekday: 2, calendar: calendar,
                                           locale: locale)
        XCTAssertEqual(Set(asWeighed.flatMap(\.rows).map(\.unit)), ["kg", "lb"])

        let inKilograms = BodyModel.weighIns(readings, today: Day(year: 2026, month: 11, day: 29), weekday: 2, unit: .kg,
                                             calendar: calendar, locale: locale)
        let rows = inKilograms.flatMap(\.rows)
        XCTAssertEqual(Set(rows.map(\.unit)), ["kg"])
        XCTAssertEqual(rows.first { $0.reading.enteredUnit == .lb }?.value, "80.0")
    }

    func testTapeReadsInCentimetresWhenChosen() throws {
        let waist = { (inches: Double, day: Int) in
            BodyMeasurement(day: Day(year: 2026, month: 11, day: day), recordedAt: TestCalendar.date(2026, 11, day, 8),
                            inches: [.waistNavel: inches])
        }
        var records = ScreenData.BodyRecords.empty
        records.measurements = [waist(31, 28), waist(30, 1)]
        let today = Day(year: 2026, month: 11, day: 29)

        let inches = try XCTUnwrap(BodyModel.make(records, today: today, weekday: 2, calendar: calendar, locale: locale).sites.first)
        XCTAssertEqual(inches.value, "31.0")

        let model = BodyModel.make(records, today: today, weekday: 2, length: .cm, calendar: calendar, locale: locale)
        XCTAssertEqual(model.length, .cm)
        let site = try XCTUnwrap(model.sites.first)
        XCTAssertEqual(site.value, "78.7")
        XCTAssertEqual(site.trend.count, 2)
        XCTAssertEqual(site.trend[0], 76.2, accuracy: 1e-9)
        XCTAssertEqual(site.trend[1], 78.74, accuracy: 1e-9)
        if let sub = site.sub { XCTAssertTrue(sub.contains(" cm since "), sub) }
    }

    // MARK: Wording

    func testWeekdayNames() {
        XCTAssertEqual(SettingsModel.weekdayName(2, calendar: calendar, locale: locale), "Monday")
        XCTAssertEqual(SettingsModel.weekdayName(1, calendar: calendar, locale: locale), "Sunday")
        XCTAssertEqual(SettingsModel.weekdayName(8, calendar: calendar, locale: locale), "—")
        XCTAssertEqual(SettingsModel.weekdays.first, 2)
        XCTAssertEqual(Set(SettingsModel.weekdays), Set(1...7))
    }

    func testSleepTargetsRunSixToTenHoursInQuarters() {
        XCTAssertEqual(SettingsModel.sleepTargets.first, 360)
        XCTAssertEqual(SettingsModel.sleepTargets.last, 600)
        XCTAssertEqual(SettingsModel.sleepTargets.count, 17)
        XCTAssertTrue(SettingsModel.sleepTargets.contains(480))
    }

    func testGoalLine() {
        let goal = SettingsModel.goal(Nutrients(energy: 2_300, protein: 160, carbs: 230, fat: 75, fiber: 35), locale: locale)
        XCTAssertEqual(goal.value, "2,300")
        XCTAssertEqual(goal.unit, "kcal")
        XCTAssertEqual(goal.sub, "Protein 160 · carbs 230 · fat 75 · fibre 35 g")

        let partial = SettingsModel.goal(Nutrients(energy: 2_000, protein: 150), locale: locale)
        XCTAssertEqual(partial.sub, "Protein 150 g")
        XCTAssertEqual(SettingsModel.goal(Nutrients(energy: 2_000), locale: locale).sub, "No macro targets")
        let inKilojoules = SettingsModel.goal(Nutrients(energy: 2_300), units: Units(energy: .kJ), locale: locale)
        XCTAssertEqual(inKilojoules.value, "9,623")
        XCTAssertEqual(inKilojoules.unit, "kJ")
        XCTAssertEqual(SettingsModel.goal(nil).value, "Not set")
        XCTAssertNil(SettingsModel.goal(nil).unit)
    }

    func testSigningText() {
        XCTAssertEqual(SettingsModel.signing(daysLeft: 5).value, "5 days left")
        XCTAssertEqual(SettingsModel.signing(daysLeft: 5).tone, .band(.green))
        XCTAssertEqual(SettingsModel.signing(daysLeft: 2).tone, .band(.yellow))
        XCTAssertEqual(SettingsModel.signing(daysLeft: 1).value, "1 day left")
        XCTAssertEqual(SettingsModel.signing(daysLeft: 1).tone, .band(.red))
        XCTAssertEqual(SettingsModel.signing(daysLeft: 0).value, "Expires today")
        XCTAssertEqual(SettingsModel.signing(daysLeft: -1).value, "Expired")
        XCTAssertEqual(SettingsModel.signing(daysLeft: nil).value, "Not signed")
        XCTAssertEqual(SettingsModel.signingSub(daysLeft: nil), "Simulator or unsigned build")
    }

    func testExportLine() {
        XCTAssertEqual(SettingsModel.exportSub(lastExport: nil), "To Files, with a password · last: never")
        XCTAssertEqual(SettingsModel.exportSub(lastExport: TestCalendar.date(2026, 11, 29, 9), calendar: calendar, locale: locale),
                       "To Files, with a password · last: Nov 29")
    }

    func testPasswordRules() {
        XCTAssertEqual(SettingsModel.passwordProblem("short", confirm: "short"), "At least 8 characters.")
        XCTAssertEqual(SettingsModel.passwordProblem("long enough", confirm: "long enougg"), "The two passwords differ.")
        XCTAssertNil(SettingsModel.passwordProblem("long enough", confirm: "long enough"))
    }

    func testRestoredLine() {
        let summary = Backup.RestoreSummary(createdAt: TestCalendar.date(2026, 11, 20, 9), dailySummaries: 1, records: 342)
        XCTAssertEqual(SettingsModel.restored(summary, calendar: calendar, locale: locale),
                       "Restored 1 day and 342 records from a backup made Nov 20.")
    }

    @MainActor
    func testBackupMessages() {
        XCTAssertEqual(Backup.message(BackupCrypto.Failure.wrongPassphraseOrDamaged),
                       "Wrong password, or the file is damaged. Nothing was changed.")
        XCTAssertEqual(Backup.message(BackupCrypto.Failure.notABackup), "That file isn't a FlowState backup.")
        XCTAssertTrue(Backup.message(Backup.Failure.newerFormat(9)).contains("format 9"))
        XCTAssertTrue(Backup.message(BackupCrypto.Failure.passphraseTooShort).contains("8 characters"))
    }

    @MainActor
    func testLastExportIsKeptOutsideTheStore() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "SettingsTests"))
        defaults.removePersistentDomain(forName: "SettingsTests")
        XCTAssertNil(Backup.lastExport(defaults))
        let date = TestCalendar.date(2026, 11, 29, 9)
        Backup.recordExport(date, defaults)
        XCTAssertEqual(Backup.lastExport(defaults), date)
        defaults.removePersistentDomain(forName: "SettingsTests")
    }

    // MARK: Saving

    @MainActor
    func testSetPreferencesSavesAndReloads() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        let before = data.revision
        XCTAssertTrue(data.setPreferences {
            $0.weightUnit = "lb"
            $0.lengthUnit = .cm
            $0.distanceUnit = .mi
            $0.energyUnit = .kJ
            $0.writeFoodToHealth = false
        })
        XCTAssertEqual(data.revision, before + 1)
        XCTAssertEqual(data.preferences.massUnit, .lb)

        let reopened = ScreenData(container: container, storeError: nil)
        XCTAssertEqual(reopened.preferences.massUnit, .lb)
        XCTAssertEqual(reopened.preferences.length, .cm)
        XCTAssertEqual(reopened.preferences.units, Units(distance: .mi, energy: .kJ))
        XCTAssertFalse(reopened.preferences.writesFood)
        XCTAssertTrue(reopened.preferences.writesWeight)
    }

    @MainActor
    func testExportThenRestoreThroughScreenData() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let data = ScreenData(container: container, storeError: nil)
        data.setPreferences { $0.weightUnit = "lb" }
        let file = try XCTUnwrap(data.exportBackup(passphrase: "correct horse"))
        XCTAssertNil(data.error)

        data.setPreferences { $0.weightUnit = "kg" }
        XCTAssertNil(data.restoreBackup(file, passphrase: "wrong horse!"))
        XCTAssertEqual(data.error, "The restore failed. Wrong password, or the file is damaged. Nothing was changed.")
        XCTAssertEqual(data.preferences.massUnit, .kg)

        let summary = try XCTUnwrap(data.restoreBackup(file, passphrase: "correct horse"))
        XCTAssertNil(data.error)
        XCTAssertGreaterThanOrEqual(summary.records, 1)
        XCTAssertEqual(data.preferences.massUnit, .lb)
    }

    @MainActor
    func testExportRefusesAShortPassword() throws {
        let data = ScreenData(container: try Persistence.makeContainer(inMemory: true), storeError: nil)
        XCTAssertNil(data.exportBackup(passphrase: "short"))
        XCTAssertEqual(data.error, "The backup failed. The password needs at least 8 characters.")
    }
}
