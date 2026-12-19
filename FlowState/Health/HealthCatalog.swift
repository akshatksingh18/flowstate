import HealthKit

/// Every Apple Health type FlowState reads or writes, asked for in one permission sheet so later
/// features need no second prompt, and the types whose changes trigger a sync.
enum HealthCatalog {
    /// One store for the whole app, as Apple recommends.
    static let store = HKHealthStore()

    static let quantityReads: [HKQuantityTypeIdentifier] = [
        .heartRate, .heartRateVariabilitySDNN, .restingHeartRate, .respiratoryRate,
        .appleSleepingWristTemperature, .oxygenSaturation, .vo2Max, .heartRateRecoveryOneMinute,
        .stepCount, .distanceWalkingRunning, .activeEnergyBurned, .basalEnergyBurned, .appleExerciseTime,
        .timeInDaylight, .walkingHeartRateAverage, .appleSleepingBreathingDisturbances, .workoutEffortScore,
        .estimatedWorkoutEffortScore, .bodyMass, .bodyFatPercentage, .height, .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal, .dietaryFiber,
        .dietaryWater, .bloodPressureSystolic, .bloodPressureDiastolic,
    ]

    static let quantityWrites: [HKQuantityTypeIdentifier] = [
        .dietaryEnergyConsumed, .dietaryProtein, .dietaryCarbohydrates, .dietaryFatTotal, .dietaryFiber, .dietaryCaffeine, .bodyMass,
        .dietaryWater,
    ]

    /// Apple Watch's heart notifications: read only, Health lets no app write them.
    static let heartAlerts: [(HKCategoryTypeIdentifier, HeartAlert.Kind)] = [
        (.highHeartRateEvent, .high), (.lowHeartRateEvent, .low), (.irregularHeartRhythmEvent, .irregular),
    ]

    static var readTypes: Set<HKObjectType> {
        var types: Set<HKObjectType> = Set(quantityReads.map { HKQuantityType($0) })
        types.insert(HKCategoryType(.sleepAnalysis))
        types.insert(HKObjectType.workoutType())
        types.insert(HKSeriesType.workoutRoute())
        types.insert(HKSeriesType.heartbeat())
        types.insert(HKCharacteristicType(.dateOfBirth))
        types.insert(HKCharacteristicType(.biologicalSex))
        types.insert(HKObjectType.stateOfMindType())
        types.insert(HKCategoryType(.mindfulSession))
        for (identifier, _) in heartAlerts { types.insert(HKCategoryType(identifier)) }
        // The iOS 26 simulator SDK predates Apple's RMSSD type. Device builds use Xcode 27.
        #if compiler(>=6.4) || !targetEnvironment(simulator)
        if #available(iOS 27, *) { types.insert(HKQuantityType(.heartRateVariabilityRMSSD)) }
        #endif
        return types
    }

    /// Food, water, body weight, and lift sessions as strength workouts.
    static var shareTypes: Set<HKSampleType> {
        var types: Set<HKSampleType> = Set(quantityWrites.map { HKQuantityType($0) })
        types.insert(HKObjectType.workoutType())
        return types
    }

    /// Types that change a day's inputs. Frequent types wake the app at most hourly; sparse ones
    /// (a night's sleep, a workout, a daily value) as soon as iOS allows. Apple's RMSSD (iOS 27) is
    /// left out: it is only compared on Diagnostics, and every sync rereads today and yesterday.
    static let observed: [(type: HKSampleType, frequency: HKUpdateFrequency)] = [
        (HKCategoryType(.sleepAnalysis), .immediate),
        (HKObjectType.workoutType(), .immediate),
        (HKSeriesType.heartbeat(), .immediate),
        (HKQuantityType(.heartRateVariabilitySDNN), .immediate),
        (HKQuantityType(.restingHeartRate), .immediate),
        (HKQuantityType(.respiratoryRate), .immediate),
        (HKQuantityType(.appleSleepingWristTemperature), .immediate),
        (HKQuantityType(.oxygenSaturation), .immediate),
        (HKQuantityType(.appleSleepingBreathingDisturbances), .immediate),
        (HKQuantityType(.bodyMass), .immediate),
        (HKObjectType.stateOfMindType(), .immediate),
        (HKCategoryType(.mindfulSession), .immediate),
        (HKCategoryType(.highHeartRateEvent), .immediate),
        (HKCategoryType(.lowHeartRateEvent), .immediate),
        (HKCategoryType(.irregularHeartRhythmEvent), .immediate),
        (HKQuantityType(.heartRate), .hourly),
        (HKQuantityType(.stepCount), .hourly),
        (HKQuantityType(.distanceWalkingRunning), .hourly),
        (HKQuantityType(.activeEnergyBurned), .hourly),
        (HKQuantityType(.basalEnergyBurned), .hourly),
        (HKQuantityType(.appleExerciseTime), .hourly),
        (HKQuantityType(.timeInDaylight), .hourly),
    ]

    static func isWatch(_ sample: HKSample) -> Bool {
        sample.sourceRevision.productType?.hasPrefix("Watch") == true
    }
}
