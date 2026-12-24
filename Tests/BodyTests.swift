import ImageIO
import SwiftData
import UniformTypeIdentifiers
import XCTest
@testable import FlowState

final class BodyTests: XCTestCase {
    private func reading(_ kilograms: Double, _ day: Int, _ hour: Int) -> WeightReading {
        let date = TestCalendar.date(2026, 11, day, hour)
        return WeightReading(id: UUID(), day: Day(date, calendar: TestCalendar.utc), kilograms: kilograms, enteredUnit: .kg,
                             measuredAt: date, revision: 1, healthRevision: nil)
    }

    func testKeepItOffComparesWithWhereTheCutEnded() throws {
        let calendar = TestCalendar.utc
        func day(_ number: Int) -> Day { Day(TestCalendar.date(2026, 11, number, 7), calendar: calendar) }
        let phases = [GoalPhase(phase: .cut, startDay: day(1), ratePerWeek: -0.5), GoalPhase(phase: .maintain, startDay: day(15))]
        let ended = (8...14).map { reading(80, $0, 7) }
        func state(_ now: Double) -> KeepItOff.State? {
            KeepItOff.state(phases: phases, readings: ended + (22...28).map { reading(now, $0, 7) }, today: day(28), calendar: calendar)
        }
        XCTAssertEqual(try XCTUnwrap(state(81)).zone, .holding)
        XCTAssertEqual(try XCTUnwrap(state(81.5)).zone, .word)
        let act = try XCTUnwrap(state(82.4))
        XCTAssertEqual(act.gain, 2.4, accuracy: 0.001)
        XCTAssertEqual(act.zone, .act)
        XCTAssertNil(KeepItOff.state(phases: [GoalPhase(phase: .maintain, startDay: day(15))], readings: ended, today: day(28), calendar: calendar))

        let us = Locale(identifier: "en_US")
        XCTAssertEqual(BodyHeading.keepItOff(KeepItOff.State(ended: 80, gain: 0.6), unit: .kg, locale: us),
                       "Within 1.4 kg of where your cut ended, 80 kg.")
        XCTAssertEqual(BodyHeading.keepItOff(KeepItOff.State(ended: 80, gain: 1.6), unit: .kg, locale: us),
                       "Up 1.6 kg since your cut ended at 80 kg; worth a look at what changed.")
        XCTAssertEqual(BodyHeading.keepItOff(KeepItOff.State(ended: 80, gain: -2), unit: .kg, locale: us),
                       "Down 2.0 kg since your cut ended at 80 kg.")
    }

    func testBloodPressureAveragesFourWeeksIntoTheAHACategories() throws {
        let calendar = TestCalendar.utc
        XCTAssertEqual(BloodPressure.category(systolic: 118, diastolic: 76), .normal)
        XCTAssertEqual(BloodPressure.category(systolic: 124, diastolic: 78), .elevated)
        XCTAssertEqual(BloodPressure.category(systolic: 118, diastolic: 82), .stageOne)
        XCTAssertEqual(BloodPressure.category(systolic: 135, diastolic: 70), .stageOne)
        XCTAssertEqual(BloodPressure.category(systolic: 128, diastolic: 92), .stageTwo)
        let today = Day(year: 2026, month: 12, day: 12)
        func reading(_ back: Int, _ systolic: Double, _ diastolic: Double) -> BloodPressureReading {
            BloodPressureReading(measuredAt: today.adding(days: -back, calendar: calendar).start(calendar: calendar).addingTimeInterval(7 * 3_600),
                                 systolic: systolic, diastolic: diastolic, source: "Cuff")
        }
        let summary = try XCTUnwrap(BloodPressure.summary([reading(40, 150, 95), reading(10, 126, 80), reading(0, 122, 76)], today: today, calendar: calendar))
        XCTAssertEqual(summary.count, 2, "the reading 40 days back is outside the 4 weeks")
        XCTAssertEqual(summary.systolic, 124)
        XCTAssertEqual(summary.diastolic, 78)
        XCTAssertEqual(summary.category, .elevated)
        XCTAssertEqual(summary.latest.systolic, 122)
        XCTAssertEqual(BloodPressurePanel.headline(summary), "Average 124/78 over 2 readings in 4 weeks: elevated.")
        let once = try XCTUnwrap(BloodPressure.summary([reading(0, 122, 76)], today: today, calendar: calendar))
        XCTAssertNil(once.category)
        XCTAssertEqual(BloodPressurePanel.headline(once), "122/76 from 1 reading; a category needs readings on 2 days.")
        XCTAssertNil(BloodPressure.summary([reading(40, 150, 95)], today: today, calendar: calendar))
    }

    func testBodyFatIsATrendOverThreeWeeksOrMore() throws {
        let calendar = TestCalendar.utc
        let today = Day(TestCalendar.date(2026, 11, 30, 12), calendar: calendar)
        func fat(_ day: Int, _ percent: Double) -> BodyFatReading {
            BodyFatReading(measuredAt: TestCalendar.date(2026, 11, day, 7), percent: percent, source: "Scale")
        }
        let falling = [fat(1, 23), fat(3, 22.8), fat(20, 22.2), fat(29, 22.0)]
        let trend = try XCTUnwrap(BodyFat.trend(falling, today: today, calendar: calendar))
        XCTAssertEqual(trend.from, 22.9, accuracy: 0.001)
        XCTAssertEqual(trend.to, 22.1, accuracy: 0.001)
        XCTAssertEqual(trend.weeks, 4)
        XCTAssertEqual(trend.source, "Scale")
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(BodyHeading.bodyFat(trend, locale: us), "Down from 22.9% to 22.1% over 4 weeks.")
        XCTAssertEqual(BodyHeading.bodyFat(BodyFat.Trend(from: 22, to: 22.3, weeks: 5, source: "Scale"), locale: us),
                       "Level at about 22.3% over 5 weeks.")

        XCTAssertNil(BodyFat.trend(Array(falling.prefix(3)), today: today, calendar: calendar))
        XCTAssertNil(BodyFat.trend([fat(20, 22), fat(22, 22), fat(25, 22), fat(29, 22)], today: today, calendar: calendar))
    }

    @MainActor
    func testWeightMustBePlausible() throws {
        XCTAssertEqual(try BodyLog.kilograms(180, .lb), 81.646_6, accuracy: 0.001)
        XCTAssertThrowsError(try BodyLog.kilograms(20, .kg)) { XCTAssertEqual($0 as? BodyLog.Failure, .implausibleWeight) }
        XCTAssertThrowsError(try BodyLog.kilograms(.nan, .kg))
    }

    func testDayWeightIsFirstReadingAndAveragesSkipEmptyDays() {
        // 2026-11-21 and 2026-11-28 are Saturdays (weekday 7).
        let readings = [reading(81, 21, 20), reading(80, 21, 7), reading(82, 24, 7), reading(79, 28, 7)]
        XCTAssertEqual(BodyProgress.dailyWeights(readings).map(\.kilograms), [80, 82, 79])

        let mean = BodyProgress.sevenDayMean(readings, endingOn: Day(year: 2026, month: 11, day: 28), calendar: TestCalendar.utc)
        XCTAssertEqual(mean?.kilograms, 80.5)
        XCTAssertEqual(mean?.days, 2)

        let blocks = BodyProgress.weekBlocks(readings, weekday: 7, calendar: TestCalendar.utc)
        XCTAssertEqual(blocks, [
            .init(start: Day(year: 2026, month: 11, day: 28), kilograms: 79, days: 1, change: -2),
            .init(start: Day(year: 2026, month: 11, day: 21), kilograms: 81, days: 2, change: nil),
        ])
    }

    func testWeeklyChangeNeedsTheWeekJustBefore() {
        // Weighed on 2026-11-07, then not again until 2026-11-21 and 2026-11-28.
        let readings = [reading(90, 7, 7), reading(81, 21, 7), reading(79, 28, 7)]
        let blocks = BodyProgress.weekBlocks(readings, weekday: 7, calendar: TestCalendar.utc)
        XCTAssertEqual(blocks.map(\.change), [-2, nil, nil])
    }

    @MainActor
    func testMeasurementsAreValidatedRoundedAndCompared() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = BodyLog(context: container.mainContext, calendar: TestCalendar.utc)
        let day = Day(year: 2026, month: 11, day: 28)
        try log.save(BodyMeasurement(day: day.adding(days: -7, calendar: TestCalendar.utc), recordedAt: TestCalendar.date(2026, 11, 21, 8),
                                     inches: [.waistNavel: 34, .neck: 15.5]))
        try log.save(BodyMeasurement(day: day, recordedAt: TestCalendar.date(2026, 11, 28, 8), inches: [.waistNavel: 33.456]))
        XCTAssertThrowsError(try log.save(BodyMeasurement(day: day, recordedAt: .now, inches: [.neck: 3]))) {
            XCTAssertEqual($0 as? BodyLog.Failure, .implausibleMeasurement(.neck))
        }
        XCTAssertThrowsError(try log.save(BodyMeasurement(day: day, recordedAt: .now, inches: [:])))

        let sessions = try log.measurements()
        XCTAssertEqual(sessions.first?[.waistNavel], 33.46)
        XCTAssertEqual(BodyProgress.change(at: .waistNavel, in: sessions[0], history: sessions) ?? 0, -0.54, accuracy: 0.0001)
        XCTAssertNil(BodyProgress.change(at: .neck, in: sessions[0], history: sessions))
        let us = Locale(identifier: "en_US")
        XCTAssertEqual(MeasurementSessionsView.line(sessions[1], .inch, locale: us), "Waist at navel 34.0 · Neck 15.5 in")
        XCTAssertEqual(MeasurementSessionsView.line(sessions[1], .cm, locale: us), "Waist at navel 86.4 · Neck 39.4 cm")

        try log.deleteMeasurement(sessions[1].id)
        XCTAssertEqual(try log.measurements().map(\.id), [sessions[0].id])
    }

    @MainActor
    func testWeighInsAreMarkedForHealth() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let context = container.mainContext
        let log = BodyLog(context: context, calendar: TestCalendar.utc)
        let first = try log.logWeight(180, .lb, at: TestCalendar.date(2026, 11, 28, 7))
        XCTAssertEqual(first.day, Day(year: 2026, month: 11, day: 28))
        XCTAssertEqual(first.healthSamples.map(\.field), [.bodyMass])
        XCTAssertTrue(first.needsHealthWrite)

        try log.correctWeight(first, to: 81, .kg)
        XCTAssertEqual(try log.readings().first?.revision, 2)
        try log.deleteWeight(first.id)
        XCTAssertTrue(try log.readings().isEmpty)
        XCTAssertTrue(try RecordStore<HealthTombstone>(context: context).all().isEmpty)
    }

    @MainActor
    func testPhaseInForceIsTheLatestStarted() throws {
        let container = try Persistence.makeContainer(inMemory: true)
        let log = BodyLog(context: container.mainContext, calendar: TestCalendar.utc)
        try log.setPhase(.cut, from: Day(year: 2026, month: 9, day: 1))
        try log.setPhase(.maintain, from: Day(year: 2026, month: 11, day: 1), targetKilograms: 78)
        XCTAssertEqual(try log.phase(on: Day(year: 2026, month: 10, day: 15))?.phase, .cut)
        XCTAssertEqual(try log.phase(on: Day(year: 2026, month: 11, day: 28))?.targetKilograms, 78)
        XCTAssertNil(try log.phase(on: Day(year: 2026, month: 8, day: 31)))
    }

    func testPhotoEncoderStripsMetadata() throws {
        let context = try XCTUnwrap(CGContext(data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(red: 0.2, green: 0.5, blue: 0.8, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 30))
        let image = try XCTUnwrap(context.makeImage())
        let original = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(original, UTType.jpeg.identifier as CFString, 1, nil))
        let metadata: [CFString: Any] = [
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 51.5, kCGImagePropertyGPSLatitudeRef: "N"] as [CFString: Any],
            kCGImagePropertyTIFFDictionary: [kCGImagePropertyTIFFMake: "TestCam"],
        ]
        CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        XCTAssertNotNil(properties(original as Data)[kCGImagePropertyGPSDictionary as String])

        let encoded = try ProgressPhotoEncoder.encode(original as Data)
        let result = properties(encoded)
        XCTAssertNil(result[kCGImagePropertyGPSDictionary as String])
        XCTAssertNil((result[kCGImagePropertyTIFFDictionary as String] as? [String: Any])?[kCGImagePropertyTIFFMake as String])
        XCTAssertEqual(result[kCGImagePropertyPixelWidth as String] as? Int, 40)
        XCTAssertThrowsError(try ProgressPhotoEncoder.encode(Data("not an image".utf8)))
    }

    private func properties(_ data: Data) -> [String: Any] {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return [:] }
        return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] ?? [:]
    }
}
