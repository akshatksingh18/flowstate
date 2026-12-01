import SwiftUI
import XCTest
@testable import FlowState

final class TextSizeTests: XCTestCase {
    func testASizeFollowsItsNearestStyle() {
        XCTAssertEqual(TextSize.nearest(15).style, .subheadline)
        XCTAssertEqual(TextSize.nearest(12.5).size, 12)
        XCTAssertEqual(TextSize.nearest(13.5).style, .footnote)
        XCTAssertEqual(TextSize.nearest(56).style, .largeTitle)
        XCTAssertEqual(TextSize.nearest(9).style, .caption2)
    }

    func testStylesRunSmallToLargeOnce() {
        let sizes = TextSize.styles.map { $0.size }
        XCTAssertEqual(sizes, sizes.sorted())
        XCTAssertEqual(Set(sizes).count, sizes.count)
        XCTAssertLessThan(TextSize.largestInTables, TextSize.largest)
    }
}
