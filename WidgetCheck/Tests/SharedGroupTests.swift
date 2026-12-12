import XCTest
@testable import WidgetCheck

final class SharedGroupTests: XCTestCase {
    private func profile(groups: [String]?) throws -> Data {
        var entitlements: [String: Any] = ["application-identifier": "TEAM.com.akshat.personal.widgetcheck.TEAM"]
        if let groups { entitlements["com.apple.security.application-groups"] = groups }
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["Name": "test", "Entitlements": entitlements], format: .xml, options: 0)
        // A real profile wraps the plist in a CMS signature; binary bytes on both sides stand in for it.
        return Data([0x30, 0x82, 0x00, 0xFF]) + plist + Data([0x00, 0xA0, 0x82])
    }

    func testReadsTheGroupsFromASignedProfile() throws {
        let groups = ["group.com.akshat.personal.widgetcheck.TEAM", "group.com.akshat.personal.widgetcheck.TEAM.TEAM"]
        XCTAssertEqual(try SharedGroup.grantedGroups(profile: profile(groups: groups)), groups)
    }

    func testAProfileWithoutGroupsGrantsNone() throws {
        XCTAssertEqual(try SharedGroup.grantedGroups(profile: profile(groups: nil)), [])
    }

    func testBytesWithoutAPlistThrow() {
        XCTAssertThrowsError(try SharedGroup.grantedGroups(profile: Data([0x30, 0x82, 0x01])))
    }

    func testChoosesTheRenamedSharedGroupOverEachBundlesDefault() {
        let granted = [
            "group.com.akshat.personal.widgetcheck.TEAM.widget.TEAM",
            "group.com.akshat.personal.widgetcheck.TEAM",
            "group.com.akshat.personal.widgetcheck.TEAM.TEAM",
        ]
        XCTAssertEqual(SharedGroup.choose(from: granted), "group.com.akshat.personal.widgetcheck.TEAM")
    }

    func testKeepsTheRequestedNameWhenNotRenamed() {
        XCTAssertEqual(SharedGroup.choose(from: [SharedGroup.requested]), SharedGroup.requested)
    }

    func testIgnoresOtherAppsGroups() {
        XCTAssertNil(SharedGroup.choose(from: ["group.com.akshat.personal.widgetcheckother", "group.other"]))
    }
}
