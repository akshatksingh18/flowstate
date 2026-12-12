import SwiftUI

/// Today's plan under the scores: the suggestion in Recovery's colour, with why. The band's mark
/// carries it without colour.
struct TodayPlanPanel: View {
    let plan: TodayPlan

    var body: some View {
        Panel("Today's plan", trailing: "a suggestion",
              footer: "From Recovery's colour, your week and your usual Strain. Training to how you recover did a little better than a fixed plan in trials; the call is yours.") {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(ScoreSummary.bandMark(plan.band).prefix(1)).foregroundStyle(Theme.color(.band(plan.band)))
                    .accessibilityHidden(true)
                Text(plan.title).font(Theme.font(18, weight: .semibold))
            }
            Text(plan.sub).font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
            if let aim = plan.aim {
                Text(aim).font(Theme.font(14, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
