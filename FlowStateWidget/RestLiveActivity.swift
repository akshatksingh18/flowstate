import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// A lift session's rest on the lock screen and in the Dynamic Island: the countdown and the next
/// set's exercise, with buttons to add 15 seconds or skip; once the rest is over it says so.
struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            VStack(spacing: 10) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.isStale ? "Rest over" : "Rest").font(.headline)
                        Text("Next: \(context.state.next)").font(.subheadline).foregroundStyle(WidgetColors.text2).lineLimit(1)
                    }
                    Spacer()
                    countdown(context.state).font(.system(size: 40, weight: .semibold)).foregroundStyle(WidgetColors.recovery)
                }
                buttons(isOver: context.isStale)
            }
            .padding()
            .activityBackgroundTint(WidgetColors.page)
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("Rest").font(.headline)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state).font(.title2).foregroundStyle(WidgetColors.recovery)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        Text("Next: \(context.state.next)").font(.subheadline).lineLimit(1)
                        buttons(isOver: context.isStale)
                    }
                }
            } compactLeading: {
                Image(systemName: "dumbbell.fill").foregroundStyle(WidgetColors.recovery)
            } compactTrailing: {
                countdown(context.state).frame(width: 44)
            } minimal: {
                countdown(context.state).frame(width: 36)
            }
        }
    }

    /// +15 s and Skip while it counts down; only Done once it is over, as in the session.
    private func buttons(isOver: Bool) -> some View {
        HStack(spacing: 10) {
            if !isOver {
                Button(intent: MoreRestIntent()) { Text("+15 s").frame(maxWidth: .infinity, minHeight: 28) }
                    .accessibilityLabel("Rest 15 seconds more")
            }
            Button(intent: SkipRestIntent()) { Text(isOver ? "Done" : "Skip").frame(maxWidth: .infinity, minHeight: 28) }
                .accessibilityLabel(isOver ? "End the rest" : "Skip the rest")
        }
        .font(.subheadline.weight(.semibold))
        .buttonStyle(.bordered)
        .tint(.white)
    }

    private func countdown(_ state: RestActivityAttributes.ContentState) -> some View {
        Text(timerInterval: state.started...max(state.started, state.ends), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
