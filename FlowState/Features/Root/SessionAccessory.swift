import SwiftUI

/// The running session above the tab bar: its name, the rest counting down or the time so far, and
/// a tap that opens it full screen.
struct SessionAccessory: View {
    let live: LiveSession
    let open: () -> Void

    @AppStorage(RestAlerts.endsKey) private var restEnds: Double = 0

    var body: some View {
        Button(action: open) {
            HStack(spacing: 10) {
                Image(systemName: live.symbol).foregroundStyle(Theme.accent).accessibilityHidden(true)
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(text(now: context.date)).monospacedDigit().lineLimit(1)
                }
                Spacer(minLength: 8)
                Text("Open").foregroundStyle(Theme.accent)
            }
            .font(Theme.font(15, weight: .semibold))
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens the session")
    }

    private func text(now: Date) -> String {
        switch live {
        case .lift(let session):
            let ends = restEnds > 0 ? Date(timeIntervalSince1970: restEnds) : nil
            return LiftText.running(session, restLeft: LiftPlan.restLeft(endsAt: ends, now: now), now: now)
        case .treadmill(let session):
            return "\(live.title) · \(LiftText.minutes(from: session.startedAt, to: now)) min"
        }
    }
}

extension View {
    /// Shows the running session above the tab bar. iOS 26.0 can't hide the bar's accessory without
    /// rebuilding every tab, so there the session shows only on Train's Lifts page.
    @ViewBuilder
    func sessionAccessory(_ live: LiveSession?, open: @escaping () -> Void) -> some View {
        if #available(iOS 26.1, *) {
            tabViewBottomAccessory(isEnabled: live != nil) {
                if let live { SessionAccessory(live: live, open: open) }
            }
        } else {
            self
        }
    }
}
