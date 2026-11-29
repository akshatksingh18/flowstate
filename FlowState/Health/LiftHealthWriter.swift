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

    /// Returns the saved workout's Health ID. Asks for the workout permission first if it was
    /// never asked.
    static func save(name: String, sessionID: UUID, start: Date, end: Date,
                     store: HKHealthStore = HealthCatalog.store) async throws -> UUID {
        guard HKHealthStore.isHealthDataAvailable() else { throw Failure.unavailable }
        let type = HKObjectType.workoutType()
        if store.authorizationStatus(for: type) == .notDetermined {
            try await store.requestAuthorization(toShare: HealthCatalog.shareTypes, read: HealthCatalog.readTypes)
        }
        guard store.authorizationStatus(for: type) == .sharingAuthorized else { throw Failure.notAllowed }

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
