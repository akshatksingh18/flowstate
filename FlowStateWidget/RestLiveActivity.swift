import ActivityKit
import SwiftUI
import WidgetKit

/// A lift session's rest on the lock screen and in the Dynamic Island: the countdown and the next
/// set's exercise; once the rest is over it says so.
struct RestLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestActivityAttributes.self) { context in
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.isStale ? "Rest over" : "Rest").font(.headline)
                    Text("Next: \(context.state.next)").font(.subheadline).foregroundStyle(WidgetColors.text2).lineLimit(1)
                }
                Spacer()
                countdown(context.state).font(.system(size: 40, weight: .semibold)).foregroundStyle(WidgetColors.recovery)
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
                    Text("Next: \(context.state.next)").font(.subheadline).lineLimit(1)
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

    private func countdown(_ state: RestActivityAttributes.ContentState) -> some View {
        Text(timerInterval: state.started...max(state.started, state.ends), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
