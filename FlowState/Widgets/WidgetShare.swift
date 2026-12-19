import Foundation
import WidgetKit

/// Hands Today to the widgets: the snapshot goes to the App Group's file and the widgets reload.
/// A build without the group (the plain IPA, the simulator) writes nothing.
@MainActor
enum WidgetShare {
    private static var last: WidgetSnapshot?

    static func snapshot(_ model: TodayModel, quiet: Bool = false, now: Date, calendar: Calendar = .current) -> WidgetSnapshot {
        WidgetSnapshot(
            day: calendar.startOfDay(for: now), written: now,
            scores: quiet ? [] : model.scores.map { WidgetSnapshot.Score(name: $0.kind.rawValue, text: $0.text, fraction: $0.fraction, isReady: $0.isReady) },
            food: quiet ? nil : model.foodHeadline?.text, plan: model.planned
        )
    }

    /// Writes today's model when it changed; the error's words when the group exists but the write failed.
    static func write(_ model: TodayModel, quiet: Bool = false, now: Date = .now) -> String? {
        guard model.isToday, RestActivity.hasExtension, let url = SharedGroup.file() else { return nil }
        let snapshot = snapshot(model, quiet: quiet, now: now)
        guard snapshot.scores != last?.scores || snapshot.food != last?.food || snapshot.plan != last?.plan
                || !(last?.isCurrent(at: now) ?? false) else { return nil }
        do {
            try JSONEncoder().encode(snapshot).write(to: url, options: .atomic)
            last = snapshot
            WidgetCenter.shared.reloadAllTimelines()
            return nil
        } catch {
            return "The widgets couldn't be updated: \(error.localizedDescription)"
        }
    }
}
