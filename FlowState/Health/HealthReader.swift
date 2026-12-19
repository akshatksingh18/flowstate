import HealthKit

/// Reads one day's window from Apple Health into a `RawDay` of plain values. Types without read
/// access simply come back empty; iOS never says which reads were refused.
enum HealthReader {
    private static let bpm = HKUnit.count().unitDivided(by: .minute())
    /// Heart rate is read this many seconds at a time: a workout records a sample every few seconds.
    private static let heartRateSlice: TimeInterval = 6 * 3600

    /// The day's inputs, read and computed off the main thread.
    static func inputs(_ day: Day, store: HKHealthStore = HealthCatalog.store) async throws -> DailyInputs {
        DailyInputs(try await rawDay(day, store: store))
    }

    static func rawDay(_ day: Day, store: HKHealthStore = HealthCatalog.store, calendar: Calendar = .current) async throws -> RawDay {
        let window = day.readWindow(calendar: calendar)
        let dayInterval = DateInterval(
            start: day.start(calendar: calendar),
            end: day.adding(days: 1, calendar: calendar).start(calendar: calendar)
        )
        var raw = RawDay(day: day)
        raw.sleep = try await sleep(window, store)
        raw.heartRate = try await heartRate(window, store)
        raw.sdnn = try await values(.heartRateVariabilitySDNN, .secondUnit(with: .milli), window, store)
        raw.appleRMSSD = try await appleRMSSD(window, store)
        // Each series takes its own query, and only the main sleep's are used.
        if let night = SleepNights.group(raw.sleep, calendar: calendar).main[day] {
            raw.beatSeries = try await beatSeries(night.window, store)
        }
        raw.restingHeartRate = try await values(.restingHeartRate, bpm, dayInterval, store)
        raw.respiratoryRate = try await values(.respiratoryRate, bpm, window, store)
        raw.wristTemperature = try await values(.appleSleepingWristTemperature, .degreeCelsius(), window, store)
        raw.breathingDisturbances = try await values(.appleSleepingBreathingDisturbances, .count(), window, store)
        raw.oxygenSaturation = try await values(.oxygenSaturation, .percent(), window, store).map {
            TimedValue(start: $0.start, end: $0.end, value: $0.value * 100)
        }
        raw.steps = try await sum(.stepCount, .count(), dayInterval, store)
        raw.hourlySteps = try await hourlySum(.stepCount, .count(), dayInterval, store)
        raw.walkingRunningDistance = try await sum(.distanceWalkingRunning, .meter(), dayInterval, store)
        raw.activeEnergy = try await sum(.activeEnergyBurned, .kilocalorie(), dayInterval, store)
        raw.basalEnergy = try await sum(.basalEnergyBurned, .kilocalorie(), dayInterval, store)
        raw.exerciseMinutes = try await sum(.appleExerciseTime, .minute(), dayInterval, store)
        raw.daylightMinutes = try await sum(.timeInDaylight, .minute(), dayInterval, store)
        raw.workouts = try await workouts(dayInterval, store)
        raw.moods = try await moods(dayInterval, store)
        raw.mindful = try await mindful(dayInterval, store)
        raw.heartAlerts = try await heartAlerts(window, store)
        return raw
    }

    /// Date of birth, biological sex and the latest height. The characteristic reads throw when
    /// the value is unset or not shared; either way it stays missing.
    static func profile(store: HKHealthStore = HealthCatalog.store) async throws -> Profile {
        var profile = Profile()
        if let birth = try? store.dateOfBirthComponents(), let year = birth.year, let month = birth.month, let day = birth.day {
            profile.birthday = Day(year: year, month: month, day: day)
        }
        switch (try? store.biologicalSex())?.biologicalSex {
        case .female: profile.sex = .female
        case .male: profile.sex = .male
        default: break
        }
        let height = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.height))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)],
            limit: 1
        )
        profile.heightCentimeters = try await height.result(for: store).first?.quantity.doubleValue(for: .meterUnit(with: .centi))
        return profile
    }

    /// Every weight since `start` that another app wrote (a smart scale, the Health app), oldest
    /// first. FlowState's own weigh-ins, written back to Health, are left out: the app has them.
    static func otherWeights(since start: Date, store: HKHealthStore = HealthCatalog.store) async throws -> [HealthWeight] {
        let own = HKSource.default().bundleIdentifier
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyMass), predicate: HKQuery.predicateForSamples(withStart: start, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).filter { $0.sourceRevision.source.bundleIdentifier != own }.map {
            HealthWeight(id: $0.uuid, measuredAt: $0.startDate, kilograms: $0.quantity.doubleValue(for: .gramUnit(with: .kilo)),
                         source: $0.sourceRevision.source.name)
        }
    }

    /// Body fat other apps wrote since `start`, oldest first; FlowState writes none.
    static func otherBodyFat(since start: Date, store: HKHealthStore = HealthCatalog.store) async throws -> [BodyFatReading] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(.bodyFatPercentage), predicate: HKQuery.predicateForSamples(withStart: start, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map {
            BodyFatReading(measuredAt: $0.startDate, percent: $0.quantity.doubleValue(for: .percent()) * 100, source: $0.sourceRevision.source.name)
        }
    }

    /// Blood pressure other apps wrote since `start`, oldest first: each of Health's blood pressure
    /// records with both its numbers.
    static func bloodPressure(since start: Date, store: HKHealthStore = HealthCatalog.store) async throws -> [BloodPressureReading] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.correlation(type: HKCorrelationType(.bloodPressure), predicate: HKQuery.predicateForSamples(withStart: start, end: nil))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        let mmHg = HKUnit.millimeterOfMercury()
        return try await descriptor.result(for: store).compactMap { record in
            func value(_ id: HKQuantityTypeIdentifier) -> Double? {
                (record.objects(for: HKQuantityType(id)).first as? HKQuantitySample)?.quantity.doubleValue(for: mmHg)
            }
            guard let systolic = value(.bloodPressureSystolic), let diastolic = value(.bloodPressureDiastolic) else { return nil }
            return BloodPressureReading(measuredAt: record.startDate, systolic: systolic, diastolic: diastolic,
                                        source: record.sourceRevision.source.name)
        }
    }

    /// ml of water other apps logged in Health on `day`; FlowState's own drinks are left out, since
    /// the app has them. Nil when none was logged or water can't be read.
    static func otherWater(on day: Day, store: HKHealthStore = HealthCatalog.store, calendar: Calendar = .current) async throws -> Double? {
        let interval = DateInterval(start: day.start(calendar: calendar), end: day.adding(days: 1, calendar: calendar).start(calendar: calendar))
        let others = NSCompoundPredicate(andPredicateWithSubpredicates: [
            overlapping(interval), NSCompoundPredicate(notPredicateWithSubpredicate: HKQuery.predicateForObjects(from: HKSource.default())),
        ])
        let descriptor = HKStatisticsQueryDescriptor(predicate: .quantitySample(type: HKQuantityType(.dietaryWater), predicate: others),
                                                     options: .cumulativeSum)
        return try await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: .literUnit(with: .milli))
    }

    private static func overlapping(_ interval: DateInterval) -> NSPredicate {
        HKQuery.predicateForSamples(withStart: interval.start, end: interval.end)
    }

    private static func values(
        _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ interval: DateInterval, _ store: HKHealthStore
    ) async throws -> [TimedValue] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id), predicate: overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map {
            TimedValue(start: $0.startDate, end: $0.endDate, value: $0.quantity.doubleValue(for: unit))
        }
    }

    /// Apple's own RMSSD readings, iOS 27 only. Empty on iOS 26, and while Health has not yet been
    /// asked for the type: an update adds it before the person answers Today's note, and the rest
    /// of the day must still read. Any other error is thrown.
    private static func appleRMSSD(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [TimedValue] {
        #if targetEnvironment(simulator) && compiler(<6.4)
        return []
        #else
        guard #available(iOS 27, *) else { return [] }
        do {
            return try await values(.heartRateVariabilityRMSSD, .secondUnit(with: .milli), interval, store)
        } catch let error as HKError where error.code == .errorAuthorizationNotDetermined {
            return []
        }
        #endif
    }

    private static func heartRate(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [TimedValue] {
        var values: [TimedValue] = []
        for slice in HealthSamples.slices(interval, length: heartRateSlice) {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.quantitySample(type: HKQuantityType(.heartRate), predicate: overlapping(slice))],
                sortDescriptors: [SortDescriptor(\.startDate)]
            )
            // A sample reaching into two slices belongs to the one it starts in.
            let samples = try await descriptor.result(for: store).filter {
                $0.startDate < slice.end && ($0.startDate >= slice.start || slice.start == interval.start)
            }
            values += try await HealthSamples.values(samples, bpm, store)
        }
        return values
    }

    /// Day total from a statistics query, which deduplicates overlapping iPhone and Watch samples.
    private static func sum(
        _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ interval: DateInterval, _ store: HKHealthStore
    ) async throws -> Double? {
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: overlapping(interval)),
            options: .cumulativeSum
        )
        return try await descriptor.result(for: store)?.sumQuantity()?.doubleValue(for: unit)
    }

    /// Hour totals from the start of `interval`, deduplicated as `sum`; an hour with none is 0.
    private static func hourlySum(
        _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, _ interval: DateInterval, _ store: HKHealthStore
    ) async throws -> [Double] {
        let descriptor = HKStatisticsCollectionQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: overlapping(interval)),
            options: .cumulativeSum, anchorDate: interval.start, intervalComponents: DateComponents(hour: 1)
        )
        var hours = Array(repeating: 0.0, count: max(0, Int((interval.duration / 3_600).rounded())))
        for statistics in try await descriptor.result(for: store).statistics() {
            let index = Int(statistics.startDate.timeIntervalSince(interval.start) / 3_600)
            guard hours.indices.contains(index) else { continue }
            hours[index] = statistics.sumQuantity()?.doubleValue(for: unit) ?? 0
        }
        return hours
    }

    private static func sleep(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [SleepSegment] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).compactMap { sample in
            guard let stage = stage(sample.value) else { return nil }
            let zone = (sample.metadata?[HKMetadataKeyTimeZone] as? String).flatMap(TimeZone.init(identifier:))
            return SleepSegment(start: sample.startDate, end: sample.endDate, stage: stage, fromWatch: HealthCatalog.isWatch(sample),
                                timeZone: zone)
        }
    }

    private static func stage(_ value: Int) -> SleepSegment.Stage? {
        switch HKCategoryValueSleepAnalysis(rawValue: value) {
        case .inBed: .inBed
        case .awake: .awake
        case .asleepCore: .core
        case .asleepDeep: .deep
        case .asleepREM: .rem
        case .asleepUnspecified: .unspecified
        default: nil
        }
    }

    private static func beatSeries(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [BeatSeries] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.sample(type: HKSeriesType.heartbeat(), predicate: overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        var series: [BeatSeries] = []
        for case let sample as HKHeartbeatSeriesSample in try await descriptor.result(for: store) {
            var beats: [HeartRateVariability.Beat] = []
            for try await beat in HKHeartbeatSeriesQueryDescriptor(sample).results(for: store) {
                beats.append(.init(time: beat.timeIntervalSinceStart, precededByGap: beat.precededByGap))
            }
            series.append(BeatSeries(start: sample.startDate, beats: beats))
        }
        return series
    }

    private static func moods(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [MoodLog] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.sample(type: HKObjectType.stateOfMindType(), predicate: overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).compactMap { sample in
            guard let mood = sample as? HKStateOfMind, let feeling = feeling(mood.valenceClassification) else { return nil }
            return MoodLog(time: mood.startDate, kind: mood.kind == .dailyMood ? .daily : .momentary, valence: mood.valence,
                           feeling: feeling, labels: mood.labels.compactMap { MoodLog.labelWord($0.rawValue) })
        }
    }

    /// Mindful sessions (the Watch's Mindfulness app, Headspace and others) as their time spans.
    private static func mindful(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [DateInterval] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.mindfulSession), predicate: overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map { DateInterval(start: $0.startDate, end: max($0.startDate, $0.endDate)) }
    }

    /// Apple Watch's high, low and irregular rhythm notifications, with the bpm setting high and
    /// low carry in their metadata.
    private static func heartAlerts(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [HeartAlert] {
        var alerts: [HeartAlert] = []
        for (identifier, kind) in HealthCatalog.heartAlerts {
            let descriptor = HKSampleQueryDescriptor(
                predicates: [.categorySample(type: HKCategoryType(identifier), predicate: overlapping(interval))],
                sortDescriptors: [SortDescriptor(\.startDate)]
            )
            alerts += try await descriptor.result(for: store).map { sample in
                let threshold = sample.metadata?[HKMetadataKeyHeartRateEventThreshold] as? HKQuantity
                return HeartAlert(kind: kind, time: sample.startDate,
                                  threshold: threshold.flatMap { $0.is(compatibleWith: bpm) ? $0.doubleValue(for: bpm) : nil })
            }
        }
        return alerts.sorted { $0.time < $1.time }
    }

    private static func feeling(_ classification: HKStateOfMind.ValenceClassification) -> MoodLog.Feeling? {
        switch classification {
        case .veryUnpleasant: .veryUnpleasant
        case .unpleasant: .unpleasant
        case .slightlyUnpleasant: .slightlyUnpleasant
        case .neutral: .neutral
        case .slightlyPleasant: .slightlyPleasant
        case .pleasant: .pleasant
        case .veryPleasant: .veryPleasant
        @unknown default: nil
        }
    }

    private static func workouts(_ interval: DateInterval, _ store: HKHealthStore) async throws -> [WorkoutRecord] {
        let descriptor = HKSampleQueryDescriptor(
            predicates: [.workout(overlapping(interval))],
            sortDescriptors: [SortDescriptor(\.startDate)]
        )
        return try await descriptor.result(for: store).map { workout in
            WorkoutRecord(
                activity: workout.workoutActivityType.rawValue,
                start: workout.startDate,
                end: workout.endDate,
                activeEnergy: workout.statistics(for: HKQuantityType(.activeEnergyBurned))?
                    .sumQuantity()?.doubleValue(for: .kilocalorie()),
                fromWatch: HealthCatalog.isWatch(workout),
                distance: workout.statistics(for: HKQuantityType(.distanceWalkingRunning))?
                    .sumQuantity()?.doubleValue(for: .meter()),
                elevationGain: (workout.metadata?[HKMetadataKeyElevationAscended] as? HKQuantity)?.doubleValue(for: .meter()),
                maxHeartRate: workout.statistics(for: HKQuantityType(.heartRate))?
                    .maximumQuantity()?.doubleValue(for: bpm)
            )
        }
    }
}
