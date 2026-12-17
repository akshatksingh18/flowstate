import SwiftUI

/// Food's week, as the WHOOP app had it: the month's name (it opens the month), the week's seven
/// days each marked logged or not, and a step a week back or on. Pure parts in `FoodWeek`.
struct FoodWeekStrip: View {
    @Binding var day: Day
    let foodDays: Set<Day>
    let history: [DailyInputs]
    /// The week's first day, 1 Sunday ... 7 Saturday.
    let weekday: Int

    @Environment(\.tabIsCurrent) private var tabIsCurrent
    @State private var choosing = false

    var body: some View {
        let today = Day(.now)
        let week = FoodWeek.make(containing: day, weekday: weekday)
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                step("chevron.left", name: "Previous week") { day = day.adding(days: -7) }
                Spacer(minLength: 4)
                Button { choosing = true } label: {
                    HStack(spacing: 6) {
                        Text(week.title).font(Theme.font(15, weight: .semibold))
                        Image(systemName: "chevron.down").font(Theme.font(11, weight: .semibold)).foregroundStyle(Theme.text2)
                    }
                    .frame(minWidth: 120, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the month")
                Spacer(minLength: 4)
                step("chevron.right", name: "Next week") { day = min(day.adding(days: 7), today) }
                    .disabled(week.days.last.map { $0 >= today } ?? true)
                    .opacity(week.days.last.map { $0 >= today } ?? true ? 0.3 : 1)
            }
            HStack(spacing: 2) {
                ForEach(week.days.indices, id: \.self) { index in
                    cell(week.days[index], letter: week.letters[index], today: today)
                }
            }
            // Seven days can't stack, and a number grown past its circle shows "...": capped as
            // the month's grid is.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
        }
        .foregroundStyle(Theme.text)
        .padding(.bottom, 4)
        .background(RoundedRectangle(cornerRadius: 22).fill(Theme.surfaceHigh))
        .gesture(DragGesture(minimumDistance: 30).onEnded { drag in
            guard abs(drag.translation.width) > abs(drag.translation.height) else { return }
            if drag.translation.width < 0 {
                if let last = week.days.last, last < today { day = min(day.adding(days: 7), today) }
            } else {
                day = day.adding(days: -7)
            }
        })
        .sheet(isPresented: $choosing) {
            MonthView(day: $day, history: history, weekday: weekday, shown: day, foodDays: foodDays)
        }
        .task {
            if DemoMode.page == "food-month", tabIsCurrent { choosing = true }
        }
    }

    @ViewBuilder
    private func cell(_ cell: Day, letter: String, today: Day) -> some View {
        let mark = FoodWeek.mark(cell, foodDays: foodDays, today: today)
        let selected = cell == day
        Button {
            Haptics.tick()
            day = cell
        } label: {
            VStack(spacing: 4) {
                Text(letter).font(Theme.font(11)).foregroundStyle(Theme.text2)
                Text(verbatim: "\(cell.day)").font(Theme.number(15, weight: cell == today ? .bold : .regular))
                    .foregroundStyle(selected ? Color.black : cell == today ? Theme.accent : Theme.text)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: 32, height: 32)
                    .background(Circle().fill(selected ? Theme.accent : .clear))
                FoodWeek.MarkView(mark: mark)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(mark == .future)
        .opacity(mark == .future ? 0.35 : 1)
        .accessibilityLabel(Format.dayTitle(cell, today: today))
        .accessibilityValue(mark.words)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func step(_ symbol: String, name: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tick()
            action()
        } label: {
            Image(systemName: symbol).frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }
}

/// The week a day falls in, and how each day is marked. Pure.
struct FoodWeek: Equatable {
    enum Mark: Equatable {
        case logged, empty, future

        var words: String {
            switch self {
            case .logged: "Food logged"
            case .empty: "Nothing logged"
            case .future: "Not yet"
            }
        }
    }

    let days: [Day]
    /// The weekday letters, from the week's first day.
    let letters: [String]
    /// The shown day's month: "December 2026".
    let title: String

    static func make(containing day: Day, weekday: Int, calendar: Calendar = .current, locale: Locale = .current) -> FoodWeek {
        let start = day.weekStart(weekday: weekday, calendar: calendar)
        let grid = MonthGrid.make(containing: day, weekday: weekday, calendar: calendar, locale: locale)
        return FoodWeek(days: (0..<7).map { start.adding(days: $0, calendar: calendar) }, letters: grid.letters, title: grid.title)
    }

    static func mark(_ day: Day, foodDays: Set<Day>, today: Day) -> Mark {
        if day > today { return .future }
        return foodDays.contains(day) ? .logged : .empty
    }

    /// "11 of 14 days with food", for a month up to today; nil before the month starts.
    static func monthCount(_ grid: MonthGrid, foodDays: Set<Day>, today: Day) -> String? {
        let past = grid.weeks.joined().compactMap { $0 }.filter { $0 <= today }
        guard !past.isEmpty else { return nil }
        let logged = past.filter { foodDays.contains($0) }.count
        return "\(logged) of \(past.count) \(past.count == 1 ? "day" : "days") with food"
    }

    /// A filled dot for a day with food, a ring for a day without, nothing ahead.
    struct MarkView: View {
        let mark: Mark

        var body: some View {
            switch mark {
            case .logged: Circle().fill(Theme.accent).frame(width: 7, height: 7)
            case .empty: Circle().strokeBorder(Theme.text2.opacity(0.6), lineWidth: 1).frame(width: 7, height: 7)
            case .future: Color.clear.frame(width: 7, height: 7)
            }
        }
    }
}
