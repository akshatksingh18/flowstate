import SwiftUI
import WidgetKit

@main
struct WidgetCheckBundle: WidgetBundle {
    var body: some Widget {
        CheckWidget()
        RestTimerLiveActivity()
    }
}

struct CheckEntry: TimelineEntry {
    let date: Date
    let shared: String
}

struct CheckProvider: TimelineProvider {
    func placeholder(in context: Context) -> CheckEntry {
        CheckEntry(date: .now, shared: "Shared: waiting")
    }

    func getSnapshot(in context: Context, completion: @escaping (CheckEntry) -> Void) {
        completion(entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CheckEntry>) -> Void) {
        let now = entry()
        completion(Timeline(entries: [now], policy: .after(now.date.addingTimeInterval(30 * 60))))
    }

    /// Today's date and the time the app last wrote to the shared container, or why it can't be read.
    private func entry() -> CheckEntry {
        let shared: String
        switch SharedGroup.sharedFile() {
        case .success(let url):
            do {
                let text = try String(contentsOf: url, encoding: .utf8)
                if let written = try? Date(text, strategy: .iso8601) {
                    shared = "App wrote \(written.formatted(date: .omitted, time: .shortened))"
                } else {
                    shared = "Shared file unreadable: \(text.prefix(24))"
                }
            } catch {
                shared = FileManager.default.fileExists(atPath: url.path)
                    ? "Shared read failed: \(error.localizedDescription)"
                    : "Shared: open the app once"
            }
        case .failure(let reason):
            shared = "No shared data: \(reason)"
        }
        return CheckEntry(date: .now, shared: shared)
    }
}

struct CheckWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "WidgetCheck", provider: CheckProvider()) { entry in
            CheckWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("FlowState widget check")
        .description("Shows that a widget extension survives free signing.")
        .supportedFamilies([.systemSmall, .accessoryRectangular, .accessoryInline])
    }
}

struct CheckWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: CheckEntry

    var body: some View {
        if family == .accessoryInline {
            Text("Widget check \(entry.date.formatted(date: .abbreviated, time: .omitted))")
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("FlowState widget check").font(.headline)
                Text(entry.date.formatted(date: .complete, time: .omitted))
                Text(entry.shared).font(.caption)
            }
            .minimumScaleFactor(0.6)
        }
    }
}
