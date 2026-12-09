import SwiftUI

/// The shown day's eating window under the meals, with the 7 days before's average beside it.
struct EatingWindowPanel: View {
    let week: EatingWindow.Week
    let isToday: Bool

    static let footer = "From the first to the last food of 50 kcal or more, the line Late meal uses. For reading; there is no target."

    var body: some View {
        Panel(footer: Self.footer) {
            RowView(item: RowItem("Eating window", sub: Self.sub(week, isToday: isToday),
                                  value: Format.hoursMinutes(week.window.seconds)))
        }
    }

    /// "08:00 to 22:40 · the 7 days before averaged 12h 39m"; "08:00 to 13:05 so far" today.
    static func sub(_ week: EatingWindow.Week, isToday: Bool, calendar: Calendar = .current) -> String {
        var text = "\(Format.clock(week.window.first, calendar: calendar)) to \(Format.clock(week.window.last, calendar: calendar))"
        if isToday { text += " so far" }
        if let average = week.average { text += " · the 7 days before averaged \(Format.hoursMinutes(average))" }
        return text
    }
}
