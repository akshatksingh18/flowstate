import ActivityKit
import Foundation

/// The rest timer on the lock screen and in the Dynamic Island while a lift session rests. Only a
/// build carrying the widget extension, which draws it, starts one.
@MainActor
final class RestActivity {
    static let shared = RestActivity()
    static let extensionName = "FlowStateWidget.appex"

    /// Whether this build carries the widget extension.
    static var hasExtension: Bool {
        guard let plugIns = Bundle.main.builtInPlugInsURL else { return false }
        return FileManager.default.fileExists(atPath: plugIns.appendingPathComponent(extensionName).path)
    }

    /// Starts the activity, or moves the running one to the new end; the error's words when it
    /// couldn't start.
    func show(ends: Date, next: String, now: Date = .now) async -> String? {
        guard Self.hasExtension, ActivityAuthorizationInfo().areActivitiesEnabled, ends > now else { return nil }
        let content = ActivityContent(state: RestActivityAttributes.ContentState(started: now, ends: ends, next: next), staleDate: ends)
        if let running = Activity<RestActivityAttributes>.activities.first(where: { $0.activityState == .active }) {
            await running.update(content)
            return nil
        }
        do {
            _ = try Activity.request(attributes: RestActivityAttributes(session: "Rest"), content: content, pushType: nil)
            return nil
        } catch {
            return "The lock-screen rest timer couldn't start: \(error.localizedDescription)"
        }
    }

    /// Ends every rest activity at once.
    func end() async {
        for activity in Activity<RestActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
