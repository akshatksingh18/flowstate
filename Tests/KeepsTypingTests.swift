import XCTest
@testable import FlowState

final class KeepsTypingTests: XCTestCase {
    func testAnUntouchedFormStillClosesByPullingDown() {
        XCTAssertFalse(KeepsTyping.isChanged(["", "40"], from: ["", "40"]))
        XCTAssertFalse(KeepsTyping<[String]>.isChanged(["Oats"], from: nil))
    }

    func testTypingKeepsTheSheetOpenUntilItIsUndone() {
        XCTAssertTrue(KeepsTyping.isChanged(["Oats", "40"], from: ["", "40"]))
        XCTAssertFalse(KeepsTyping.isChanged(["", "40"], from: ["", "40"]))
    }
}
