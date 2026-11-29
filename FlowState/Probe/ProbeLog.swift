import Foundation

/// Small on-device record for the phase 1 gate: when the app was first launched (it must survive
/// a seven-day refresh) and how often HealthKit woke it in the background.
enum ProbeLog {
    private static let firstLaunchKey = "probe.firstLaunch"
    private static let wakeCountKey = "probe.backgroundWakeCount"
    private static let lastWakeKey = "probe.lastBackgroundWake"

    static func markFirstLaunch(now: Date = .now, defaults: UserDefaults = .standard) {
        if defaults.object(forKey: firstLaunchKey) == nil { defaults.set(now, forKey: firstLaunchKey) }
    }

    static func recordBackgroundWake(now: Date = .now, defaults: UserDefaults = .standard) {
        defaults.set(defaults.integer(forKey: wakeCountKey) + 1, forKey: wakeCountKey)
        defaults.set(now, forKey: lastWakeKey)
    }

    static func firstLaunch(defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: firstLaunchKey) as? Date
    }

    static func wakeCount(defaults: UserDefaults = .standard) -> Int {
        defaults.integer(forKey: wakeCountKey)
    }

    static func lastWake(defaults: UserDefaults = .standard) -> Date? {
        defaults.object(forKey: lastWakeKey) as? Date
    }
}
