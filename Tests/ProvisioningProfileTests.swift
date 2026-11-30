import HealthKit
import XCTest
@testable import FlowState

final class ProvisioningProfileTests: XCTestCase {
    private let expiry = Date(timeIntervalSince1970: 1_800_000_000)

    /// A profile-shaped blob: binary noise, the XML plist, more noise, as in a CMS container.
    private func profileData(entitlements: [String: Any]) throws -> Data {
        let plist = try PropertyListSerialization.data(
            fromPropertyList: ["ExpirationDate": expiry, "Entitlements": entitlements],
            format: .xml,
            options: 0
        )
        return Data([0x30, 0x82, 0x01, 0xFF]) + plist + Data([0x00, 0xA0, 0x82])
    }

    func testReadsHealthKitGrantsAndExpiry() throws {
        let data = try profileData(entitlements: [
            "com.apple.developer.healthkit": true,
            "com.apple.developer.healthkit.access": [String](),
            "com.apple.developer.healthkit.background-delivery": true,
        ])
        let profile = try XCTUnwrap(ProvisioningProfile.parse(data))
        XCTAssertTrue(profile.healthKit)
        XCTAssertTrue(profile.healthKitBackgroundDelivery)
        XCTAssertEqual(profile.expiry, expiry)
    }

    func testMissingHealthKitReadsAsNotGranted() throws {
        let profile = try XCTUnwrap(ProvisioningProfile.parse(profileData(entitlements: ["get-task-allow": true])))
        XCTAssertFalse(profile.healthKit)
        XCTAssertFalse(profile.healthKitBackgroundDelivery)
    }

    func testHidesTeamAndAppIdentifiers() throws {
        let data = try profileData(entitlements: [
            "application-identifier": "TEAM.example",
            "com.apple.developer.team-identifier": "TEAM",
            "keychain-access-groups": ["TEAM.*"],
            "com.apple.developer.healthkit": true,
        ])
        let profile = try XCTUnwrap(ProvisioningProfile.parse(data))
        XCTAssertEqual(profile.entitlementKeys, ["com.apple.developer.healthkit"])
    }

    func testRejectsDataWithoutPlist() {
        XCTAssertNil(ProvisioningProfile.parse(Data("not a profile".utf8)))
    }

    func testDaysLeftRoundsDown() throws {
        let profile = try XCTUnwrap(ProvisioningProfile.parse(profileData(entitlements: [:])))
        XCTAssertEqual(profile.daysLeft(now: expiry.addingTimeInterval(-2.9 * 86_400)), 2)
        XCTAssertEqual(profile.daysLeft(now: expiry.addingTimeInterval(-0.5 * 86_400)), 0)
    }
}

final class ProbeLogTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: "ProbeLogTests")
        defaults.removePersistentDomain(forName: "ProbeLogTests")
    }

    func testFirstLaunchIsKeptAcrossLaunches() {
        let first = Date(timeIntervalSince1970: 1_000)
        ProbeLog.markFirstLaunch(now: first, defaults: defaults)
        ProbeLog.markFirstLaunch(now: Date(timeIntervalSince1970: 2_000), defaults: defaults)
        XCTAssertEqual(ProbeLog.firstLaunch(defaults: defaults), first)
    }

    func testBackgroundWakesCount() {
        let last = Date(timeIntervalSince1970: 5_000)
        ProbeLog.recordBackgroundWake(now: Date(timeIntervalSince1970: 4_000), defaults: defaults)
        ProbeLog.recordBackgroundWake(now: last, defaults: defaults)
        XCTAssertEqual(ProbeLog.wakeCount(defaults: defaults), 2)
        XCTAssertEqual(ProbeLog.lastWake(defaults: defaults), last)
    }
}

final class HealthAccessTextTests: XCTestCase {
    func testUnaskedTypesReadAsNotRequested() {
        XCTAssertEqual(HealthProbe.accessText([("Fat", .notDetermined), ("Workouts", .notDetermined)]), "Not requested yet")
    }

    func testHealthIsUnaskedUntilAnyTypeIsAnswered() {
        XCTAssertTrue(HealthProbe.isUnasked([.notDetermined, .notDetermined]))
        XCTAssertFalse(HealthProbe.isUnasked([.notDetermined, .sharingDenied]))
        XCTAssertFalse(HealthProbe.isUnasked([]))
    }

    func testAnyAnswerListsEveryTypeByName() {
        let text = HealthProbe.accessText([("Workouts", .sharingDenied), ("Fat", .sharingAuthorized), ("Fiber", .notDetermined)])
        XCTAssertTrue(text.hasPrefix("Answered. Write: Fat allowed, Fiber not asked, Workouts denied."), text)
    }
}
