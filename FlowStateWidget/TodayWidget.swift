import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    /// Nil until the app has written one.
    let snapshot: WidgetSnapshot?
}

/// Reads what the app last wrote; a new entry at midnight shows the day has turned until the app
/// opens again.
struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, snapshot: .placeholder())
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        completion(TodayEntry(date: .now, snapshot: SharedGroup.read() ?? (context.isPreview ? .placeholder() : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date.now
        let snapshot = SharedGroup.read()
        let calendar = Calendar.current
        var entries = [TodayEntry(date: now, snapshot: snapshot)]
        if let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) {
            entries.append(TodayEntry(date: midnight, snapshot: snapshot))
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

/// Today's scores, food left and plan, on the home screen (small, medium) and the lock screen
/// (rectangular, circular, inline).
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FlowStateToday", provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetColors.page }
        }
        .configurationDisplayName("Today")
        .description("Recovery, Strain and Sleep, food left and the day's plan.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    private var current: WidgetSnapshot? {
        guard let snapshot = entry.snapshot, snapshot.isCurrent(at: entry.date) else { return nil }
        return snapshot
    }

    var body: some View {
        if let snapshot = current, snapshot.scores.isEmpty && snapshot.food == nil {
            Text(snapshot.plan.first ?? "FlowState").font(.headline)
        } else if let snapshot = current {
            switch family {
            case .accessoryInline: Text(TodayWidgetText.inline(snapshot))
            case .accessoryCircular: circular(snapshot)
            case .accessoryRectangular: rectangular(snapshot)
            case .systemMedium: medium(snapshot)
            default: small(snapshot)
            }
        } else {
            Text(family == .accessoryInline ? "FlowState: open for today" : "Open FlowState for today's scores")
                .font(.footnote)
                .foregroundStyle(WidgetColors.text2)
        }
    }

    private func circular(_ snapshot: WidgetSnapshot) -> some View {
        let recovery = snapshot.score("Recovery")
        return Gauge(value: recovery?.isReady == true ? recovery?.fraction ?? 0 : 0) {
            Text("R")
        } currentValueLabel: {
            Text(recovery?.text ?? "—")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetAccentable()
    }

    private func rectangular(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(TodayWidgetText.scores(snapshot)).font(.headline).widgetAccentable()
            if let food = snapshot.food { Text(food).font(.caption) }
            if let plan = snapshot.plan.first { Text(TodayWidgetText.shortPlan(plan)).font(.caption2).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func small(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(snapshot.scores, id: \.name) { score in
                HStack(alignment: .firstTextBaseline) {
                    Text(score.name).font(.caption).foregroundStyle(WidgetColors.text2)
                    Spacer()
                    Text(score.text).font(.title3.weight(.semibold)).foregroundStyle(WidgetColors.score(score.name))
                }
            }
            Spacer(minLength: 0)
            if let food = snapshot.food { Text(food).font(.caption2).foregroundStyle(.white).lineLimit(2) }
        }
    }

    private func medium(_ snapshot: WidgetSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 14) {
                ForEach(snapshot.scores, id: \.name) { score in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(score.name).font(.caption).foregroundStyle(WidgetColors.text2)
                        Text(score.text).font(.title.weight(.bold)).foregroundStyle(WidgetColors.score(score.name))
                        bar(score)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Spacer(minLength: 0)
            if let food = snapshot.food { Text(food).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(1) }
            ForEach(snapshot.plan, id: \.self) { Text($0).font(.caption).foregroundStyle(WidgetColors.text2).lineLimit(1) }
        }
    }

    /// How full the score is; an empty track while it waits.
    private func bar(_ score: WidgetSnapshot.Score) -> some View {
        let color = WidgetColors.score(score.name)
        return Capsule().fill(color.opacity(0.25)).frame(height: 6)
            .overlay {
                GeometryReader { space in
                    Capsule().fill(color).frame(width: score.isReady ? space.size.width * min(max(score.fraction, 0), 1) : 0)
                }
            }
            .accessibilityHidden(true)
    }
}
