import HealthKit
import XCTest
@testable import FlowState

final class HealthProblemTests: XCTestCase {
    func testAMissingConnectionIsSaidPlainly() {
        XCTAssertEqual(HealthProblem.words(HKError(.errorAuthorizationNotDetermined)), "Apple Health isn't connected yet.")
        XCTAssertEqual(HealthProblem.words(CocoaError(.fileNoSuchFile)), CocoaError(.fileNoSuchFile).localizedDescription)
    }

    func testOnlyAMissingConnectionIsNoFailure() {
        XCTAssertTrue(HealthProblem.isUnconnected(HKError(.errorAuthorizationNotDetermined)))
        XCTAssertFalse(HealthProblem.isUnconnected(HKError(.errorDatabaseInaccessible)))
        XCTAssertFalse(HealthProblem.isUnconnected(CocoaError(.fileNoSuchFile)))
    }
}
