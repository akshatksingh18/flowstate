import SwiftUI
import XCTest
@testable import FlowState

final class TabPagesTests: XCTestCase {
    func testTappingTheTabYouAreOnClosesEveryPushedPage() {
        for tab in AppTab.allCases {
            var pages = TabPages(current: tab)
            pages[tab].append("first")
            pages[tab].append("second")
            pages.tap(tab)
            XCTAssertTrue(pages[tab].isEmpty, tab.rawValue)
            XCTAssertEqual(pages.starts(tab), 0, tab.rawValue)
        }
    }

    func testTemporarySwitchPreservesTheChartUntilReselection() {
        var pages = TabPages(current: .today)
        pages[.today].append("recovery")
        pages.tap(.train)
        XCTAssertEqual(pages.current, .train)
        pages.tap(.today)
        XCTAssertEqual(pages.current, .today)
        XCTAssertEqual(pages[.today].count, 1)
        pages.tap(.today)
        XCTAssertTrue(pages[.today].isEmpty)
        XCTAssertEqual(pages.starts(.today), 0)
    }

    func testOpeningATabShowsItsMainPage() {
        var pages = TabPages(current: .today)
        pages[.train].append("run")
        pages.open(.train)
        XCTAssertEqual(pages.current, .train)
        XCTAssertTrue(pages[.train].isEmpty)
        pages[.train].append("split")
        pages.open(.train)
        XCTAssertTrue(pages[.train].isEmpty)
        XCTAssertEqual(pages.starts(.train), 0)
    }

    func testTappingTheMainPageStartsItAgain() {
        var pages = TabPages(current: .food)
        pages.tap(.food)
        XCTAssertEqual(pages.starts(.food), 1)
        XCTAssertEqual(pages.starts(.today), 0)
    }
}
