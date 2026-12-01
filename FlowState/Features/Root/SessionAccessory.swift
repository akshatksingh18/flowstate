import SwiftUI

/// The running lift session above the tab bar: its name, the rest counting down or the time so
/// far, and a tap that opens it.
struct SessionAccessory: View {
    let session: LiftWorkout
    let open: () -> Void

    @AppStorage(RestAlerts.endsKey) private var restEnds: Double = 0

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Image(systemName: "dumbbell").foregroundStyle(Theme.accent).accessibilityHidden(true)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let ends = restEnds > 0 ? Date(timeIntervalSince1970: restEnds) : nil
                    Text(LiftText.running(session, restLeft: LiftPlan.restLeft(endsAt: ends, now: context.date), now: context.date))
                        .monospacedDigit()
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text("Open").foregroundStyle(Theme.accent)
            }
            .font(.system(size: 15, weight: .semibold))
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the lift session")
    }
}

extension View {
    /// Shows `session` above the tab bar while `isShown`. iOS 26.0 can't hide the bar's accessory
    /// without rebuilding every tab, so there the session shows only on Train.
    @ViewBuilder
    func sessionAccessory(_ session: LiftWorkout?, isShown: Bool, open: @escaping () -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: isShown && session != nil) {
                if let session { SessionAccessory(session: session, open: open) }
            }
        } else {
            self
        }
    }
}
