import SwiftUI

struct RunPlanCard: View {
    let data: ScreenData
    let plan: WeekPlan
    let carried: Bool
    let schedule: () -> Void

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 12) {
                Label(carried ? "Carried over this week" : "Scheduled today", systemImage: "figure.run")
                    .font(.subheadline).foregroundStyle(Theme.accent)
                Text((plan.runIndoor ? "Treadmill" : "Outdoor run") + " · \(plan.runMinutes) min")
                    .font(Theme.display(26))
                Button {
                    if plan.runIndoor { _ = data.startTreadmill(.run) } else { schedule() }
                } label: {
                    Text(plan.runIndoor ? "Start treadmill" : "Review run plan")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                        .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.page)
                }.buttonStyle(.plain)
                if plan.runIndoor { Button("Move run", action: schedule) }
            }
        }
    }
}
