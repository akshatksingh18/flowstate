import Foundation

/// One item of the app icon's long press. Pure. iOS keeps the items as they were when the app was
/// last open, so none of them names a time.
struct QuickAction: Equatable {
    let action: LaunchAction
    let title: String
    let sub: String?
    let symbol: String

    /// The usual meal coming up, weight, the next or running session, and scan; what there is
    /// nothing for is left out.
    static func items(usual: UsualMeal?, lastWeight: String?, lifts: ScreenData.Lifts, units: Units = Units(),
                      gentle: Bool = false) -> [QuickAction] {
        var items: [QuickAction] = []
        if let usual {
            let energy = usual.nutrients.energy.map { "\(units.energyText($0)) \(units.energyName)" }
            items.append(QuickAction(action: .usualMeal(usual.slot), title: "Log \(usual.title.lowercased())", sub: energy, symbol: "fork.knife"))
        }
        items.append(QuickAction(action: .weight, title: "Log weight", sub: lastWeight.map { "Last \($0)" }, symbol: "scalemass"))
        if let active = lifts.active {
            items.append(QuickAction(action: .session, title: "Continue \(active.splitName ?? "session")", sub: nil, symbol: "dumbbell"))
        } else if let next = LiftPlan.next(lifts.splits, finished: lifts.finished) {
            items.append(QuickAction(action: .session, title: "Start \(next.name)", sub: "About \(RoutineTiming(next, finished: lifts.finished).minutes) min", symbol: "dumbbell"))
        }
        if gentle {
            return [QuickAction(action: .moment, title: "Take a moment", sub: nil, symbol: "leaf")]
                + items.filter { $0.action == .session }
        }
        items.append(QuickAction(action: .scan, title: "Scan food", sub: nil, symbol: "barcode.viewfinder"))
        return items
    }
}
