import HealthKit

/// Saves a finished lift session to Apple Health as a traditional strength training workout:
/// its start and end only, no energy or heart rate, so Apple's own readings stay the source.
enum LiftHealthWriter {
    enum Failure: Error, LocalizedError {
        case unavailable
        case notAllowed
        case notSaved

        var errorDescription: String? {
            switch self {
            case .unavailable: "Apple Health isn't available on this device."
            case .notAllowed: "FlowState isn't allowed to save workouts. Turn it on in Health → Sharing → Apps → FlowState."
            case .notSaved: "Apple Health didn't keep the workout."
            }
        }
    }

    /// Asks for the workout permission if it was never asked. A screen calls this before it closes:
    /// iOS can't show the permission page over a closing sheet, and the save would then wait forever. True when it asked.
    @discardableResult
    static func askIfNeeded(store: HKHealthStore = HealthCatalog.store) async throws -> Bool {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.unavailable }
        guard store.authorizationStatus(for: HKObjectType.workoutType()) == .notDetermined else { return false }
        try await store.requestAuthorization(toShare: HealthCatalog.shareTypes, read: HealthCatalog.readTypes)
        return true
    }

    /// Returns the saved workout's Health ID.
    static func save(name: String, sessionID: UUID, start: Date, end: Date,
                     store: HKHealthStore = HealthCatalog.store) async throws -> UUID {
        try await askIfNeeded(store: store)
        guard store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { throw Failure.notAllowed }

        let configuration = HKWorkoutConfiguration()
        configuration.activityType = .traditionalStrengthTraining
        configuration.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: configuration, device: .local())
        try await builder.beginCollection(at: start)
        try await builder.addMetadata([
            HKMetadataKeyWorkoutBrandName: name,
            HKMetadataKeyExternalUUID: sessionID.uuidString,
        ])
        try await builder.endCollection(at: max(end, start))
        guard let workout = try await builder.finishWorkout() else { throw Failure.notSaved }
        return workout.uuid
    }
}
