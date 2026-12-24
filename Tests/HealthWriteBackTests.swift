import HealthKit
import XCTest
@testable import FlowState

final class HealthWriteBackTests: XCTestCase {
    @MainActor
    func testFoodSampleCarriesSyncIdentityAndName() {
        let date = TestCalendar.date(2026, 11, 28, 13)
        let id = UUID()
        let sample = HealthWriteBack.quantitySample(HealthSample(
            field: .energy, value: 450, date: date,
            syncIdentifier: HealthSample.syncIdentifier(kind: FoodEntry.kind, id: id, field: .energy),
            version: 4, foodName: "Granola"
        ))
        XCTAssertEqual(sample.quantityType, HKQuantityType(.dietaryEnergyConsumed))
        XCTAssertEqual(sample.quantity.doubleValue(for: .kilocalorie()), 450)
        XCTAssertEqual(sample.startDate, date)
        XCTAssertEqual(sample.endDate, date)
        XCTAssertEqual(sample.metadata?[HKMetadataKeySyncIdentifier] as? String, "flowstate.foodEntry.\(id.uuidString).energy")
        XCTAssertEqual(sample.metadata?[HKMetadataKeySyncVersion] as? Int, 4)
        XCTAssertEqual(sample.metadata?[HKMetadataKeyFoodType] as? String, "Granola")
    }

    @MainActor
    func testWeightSampleIsKilogramsWithoutFoodName() {
        let sample = HealthWriteBack.quantitySample(HealthSample(
            field: .bodyMass, value: 81.6, date: .now, syncIdentifier: "flowstate.weightReading.x.bodyMass", version: 1, foodName: nil
        ))
        XCTAssertEqual(sample.quantityType, HKQuantityType(.bodyMass))
        XCTAssertEqual(sample.quantity.doubleValue(for: .gramUnit(with: .kilo)), 81.6, accuracy: 0.000_1)
        XCTAssertNil(sample.metadata?[HKMetadataKeyFoodType])
    }

    @MainActor
    func testWaterSampleIsMillilitres() {
        let sample = HealthWriteBack.quantitySample(HealthSample(
            field: .water, value: 250, date: .now, syncIdentifier: "flowstate.water.x.water", version: 1, foodName: nil
        ))
        XCTAssertEqual(sample.quantityType, HKQuantityType(.dietaryWater))
        XCTAssertEqual(sample.quantity.doubleValue(for: .literUnit(with: .milli)), 250, accuracy: 0.000_1)
        XCTAssertTrue(HealthCatalog.quantityReads.contains(.dietaryWater), "other apps' water is read")
    }

    func testAnEntryWaitsOnlyUntilHealthHasBeenAsked() {
        XCTAssertTrue(HealthWriteBack.mustWait([.notDetermined, .notDetermined]))
        XCTAssertTrue(HealthWriteBack.mustWait([.sharingAuthorized, .notDetermined]))
        XCTAssertFalse(HealthWriteBack.mustWait([.sharingAuthorized, .sharingDenied]))
        XCTAssertFalse(HealthWriteBack.mustWait([]))
    }

    func testEveryWrittenFieldIsInTheSharePermission() {
        let shared = Set(HealthCatalog.quantityWrites)
        for field in HealthField.allCases {
            XCTAssertTrue(shared.contains(field.identifier), "\(field) is written but never requested")
        }
    }
}
