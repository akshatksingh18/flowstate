import SwiftUI

/// Completed workouts and the Watch readings for the selected day.
extension TodayView {
    func done(_ model: TodayModel) -> some View {
        RowsPanel(model.isToday ? "Done today" : "Done", items: model.done.map { row in
            RowItem(row.label, sub: row.sub, value: row.value, unit: row.unit)
        })
    }

    func watch(_ model: TodayModel) -> some View {
        DetailSection("Watch readings", symbol: "applewatch", expanded: DemoMode.page == "watch-readings") {
            RowsPanel(nil, items: model.watch.map { tile in
                RowItem(tile.label, sub: tile.sub, value: tile.value, unit: tile.unit.isEmpty ? nil : tile.unit, color: Theme.color(tile.tone),
                        viz: tile.trend.count >= 2 ? AnyView(Sparkline(values: tile.trend, color: Theme.color(tile.tone))) : nil)
            })
        }
        .id(model.day.description + "-watch")
    }
}
