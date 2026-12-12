import ActivityKit
import SwiftUI
import WidgetKit

/// The test rest timer on the lock screen and in the Dynamic Island.
struct RestTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestTimerAttributes.self) { context in
            HStack {
                Text("FlowState rest check").font(.headline)
                Spacer()
                countdown(context.state).font(.title2)
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(context.attributes.label)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state)
                }
            } compactLeading: {
                Text(context.attributes.label)
            } compactTrailing: {
                countdown(context.state).frame(width: 44)
            } minimal: {
                countdown(context.state).frame(width: 36)
            }
        }
    }

    private func countdown(_ state: RestTimerAttributes.ContentState) -> some View {
        Text(timerInterval: state.started...max(state.started, state.ends), countsDown: true)
            .monospacedDigit()
    }
}
