import SwiftUI
import XCTest
@testable import FlowState

/// A page's modifiers must add to its type, never double it: a doubling chain of 13 on Today made a
/// type iOS took over 15 seconds to resolve at launch, and it killed the app (build 78).
@MainActor
final class ViewTypeSizeTests: XCTestCase {
    func testDemoModifiersGrowThePageTypeByOneEach() {
        let started = Date.now
        let page = Text("Today")
            .demoPage("a") { Text("1") }.demoPage("b") { Text("2") }.demoPage("c") { Text("3") }
            .demoPage("d") { Text("4") }.demoPage("e") { Text("5") }.demoPage("f") { Text("6") }
            .demoPage("g") { Text("7") }.demoPage("h") { Text("8") }.demoPage("i") { Text("9") }
            .demoPage("j") { Text("10") }.demoPage("k") { Text("11") }.demoPage("l") { Text("12") }
            .demoPage("m") { Text("13") }.demoPage("n") { Text("14") }.demoPage("o") { Text("15") }
            .demoPage("p") { Text("16") }.demoPage("q") { Text("17") }.demoPage("r") { Text("18") }
            .demoPage("s") { Text("19") }.demoPage("t") { Text("20") }
            .demoScroll().scrollsToStart()
        let name = String(reflecting: type(of: page))
        let host = UIHostingController(rootView: NavigationStack { page })
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        host.view.layoutIfNeeded()

        // Each modifier names Text once, so the type holds 21 of them, not 2^20.
        XCTAssertEqual(name.components(separatedBy: "SwiftUI.Text").count - 1, 21)
        XCTAssertLessThan(Date.now.timeIntervalSince(started), 2)
    }
}
