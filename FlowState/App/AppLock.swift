import Foundation
import LocalAuthentication
import Observation

/// The Face ID lock over the whole app. Off until turned on in Settings; then the app opens locked
/// and locks again after `grace` away. The passcode stands in when Face ID fails. Siri and the
/// icon's long press still log, because only the screens are covered.
@MainActor
@Observable
final class AppLock {
    static let key = "faceIDLock"
    /// How long the app can be away before it locks.
    static let grace: TimeInterval = 60
    static let shared = AppLock(defaults: .standard)

    private(set) var isOn: Bool
    private(set) var isLocked: Bool
    private(set) var isAsking = false
    private var leftAt: Date?
    private var opened = false
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        // The demo's "lock" page shows the cover; every other demo page runs unlocked.
        let on = DemoMode.isOn ? DemoMode.page == "lock" : defaults.bool(forKey: Self.key)
        isOn = on
        isLocked = on
    }

    /// Whether it locks after being away for `away` seconds.
    static func locks(after away: TimeInterval) -> Bool { away >= grace }

    /// The app went to the background.
    func left(at date: Date = .now) {
        if leftAt == nil { leftAt = date }
    }

    /// The app came back; it locks when it was away long enough. True when it should ask straight
    /// away: on opening and on each return from the background while locked, never after a cancelled ask.
    @discardableResult
    func returned(at date: Date = .now) -> Bool {
        let fromAway = leftAt != nil || !opened
        opened = true
        if isOn, let leftAt, Self.locks(after: date.timeIntervalSince(leftAt)) { isLocked = true }
        leftAt = nil
        return isLocked && fromAway
    }

    /// Asks for Face ID, or the passcode, and unlocks on success.
    func unlock() async {
        guard isLocked, !isAsking else { return }
        isAsking = true
        defer { isAsking = false }
        if await Self.authenticate("Unlock FlowState") == nil { isLocked = false }
    }

    /// Turning it on asks once, so a lock that can't open is never set; turning it off doesn't ask.
    /// Returns why it couldn't be turned on, or nil.
    func set(_ on: Bool) async -> String? {
        if on {
            guard !isAsking else { return nil }
            isAsking = true
            defer { isAsking = false }
            if let failure = await Self.authenticate("Turn on the Face ID lock") { return failure.isEmpty ? nil : failure }
        }
        isOn = on
        defaults.set(on, forKey: Self.key)
        if !on { isLocked = false }
        return nil
    }

    /// Nil on success; an empty string when the person cancelled; otherwise why it failed.
    private static func authenticate(_ reason: String) async -> String? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return "Face ID needs a passcode on this iPhone. Set one in iOS Settings, Face ID & Passcode."
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) ? nil : ""
        } catch let error as LAError where [LAError.Code.userCancel, .systemCancel, .appCancel].contains(error.code) {
            return ""
        } catch {
            return "Face ID didn't work: \(error.localizedDescription)"
        }
    }
}
