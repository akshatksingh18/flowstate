import SwiftUI

/// The day a page shows: a step back, the day's name, a step forward. The name opens the month.
struct DayControl: View {
    @Binding var day: Day
    let history: [DailyInputs]
    /// The week's first day, 1 Sunday ... 7 Saturday.
    let weekday: Int

    var showsDate = false

    @Environment(\.tabIsCurrent) private var tabIsCurrent
    @State private var choosing = false

    var body: some View {
        let today = Day(.now)
        HStack(spacing: 0) {
            step("chevron.left", name: "Previous day") { day = day.adding(days: -1) }
            Spacer(minLength: 4)
            Button { choosing = true } label: {
                HStack(spacing: 6) {
                    Text(showsDate && day == today ? "\(Format.weekday(day)), \(Format.shortDate(day))" : Format.dayTitle(day, today: today)).font(Theme.font(15, weight: .semibold))
                    Image(systemName: "chevron.down").font(Theme.font(11, weight: .semibold)).foregroundStyle(Theme.text2)
                }
                .frame(minWidth: 120, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Chooses another day")
            Spacer(minLength: 4)
            step("chevron.right", name: "Next day") { day = day.adding(days: 1) }
                .disabled(day >= today)
                .opacity(day >= today ? 0.3 : 1)
        }
        .foregroundStyle(Theme.text)
        .background(Capsule().fill(showsDate ? Color.clear : Theme.surface))
        .sheet(isPresented: $choosing) {
            MonthView(day: $day, history: history, weekday: weekday, shown: day)
        }
        .task {
            if DemoMode.page == "month", tabIsCurrent { choosing = true }
        }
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

/// A month of days to choose from, each with its Recovery band as a dot, or on Food a mark for
/// whether food was logged.
struct MonthView: View {
    @Binding var day: Day
    let history: [DailyInputs]
    let weekday: Int
    /// A day of the month on screen.
    @State var shown: Day
    /// Food's days with food logged; nil marks Recovery instead.
    var foodDays: Set<Day>? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var bands: [Day: Recovery.Band] = [:]

    var body: some View {
        let grid = MonthGrid.make(containing: shown, weekday: weekday)
        let today = Day(.now)
        NavigationStack {
            VStack(spacing: 14) {
                HStack {
                    month("chevron.left", name: "Previous month") { shown = grid.first.adding(days: -1) }
                    Spacer()
                    Text(grid.title).font(Theme.font(17, weight: .semibold)).accessibilityAddTraits(.isHeader)
                    Spacer()
                    month("chevron.right", name: "Next month") { shown = grid.last.adding(days: 1) }
                        .disabled(grid.last >= today)
                        .opacity(grid.last >= today ? 0.3 : 1)
                }
                Grid(horizontalSpacing: 0, verticalSpacing: 2) {
                    GridRow {
                        ForEach(grid.letters.indices, id: \.self) { index in
                            Text(grid.letters[index]).font(Theme.font(12)).foregroundStyle(Theme.text2)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .accessibilityHidden(true)
                    ForEach(grid.weeks.indices, id: \.self) { row in
                        GridRow {
                            ForEach(0..<7, id: \.self) { column in
                                cell(grid.weeks[row][column], today: today)
                            }
                        }
                    }
                }
                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                if let foodDays {
                    Text([FoodWeek.monthCount(grid, foodDays: foodDays, today: today), "A dot: food logged. A ring: nothing logged."]
                        .compactMap { $0 }.joined(separator: ". "))
                        .font(.caption).foregroundStyle(Theme.text2)
                } else {
                    Text("A dot is that day's Recovery. No dot: no data.").font(.caption).foregroundStyle(Theme.text2)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle("Choose a day")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .flowPage()
            .task(id: grid.first) { if foodDays == nil { bands = grid.bands(history) } }
        }
        .presentationDetents([.height(520), .large])
    }

    private func month(_ symbol: String, name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).frame(width: 44, height: 44).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
    }

    @ViewBuilder
    private func cell(_ cell: Day?, today: Day) -> some View {
        if let cell, cell <= today {
            let selected = cell == day
            let band = bands[cell]
            Button {
                day = cell
                dismiss()
            } label: {
                VStack(spacing: 4) {
                    Text(verbatim: "\(cell.day)").font(Theme.number(15, weight: cell == today ? .bold : .regular))
                        .foregroundStyle(selected ? AnyShapeStyle(Color.black) : cell == today ? AnyShapeStyle(.tint) : AnyShapeStyle(Theme.text))
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.clear)))
                    if let foodDays {
                        FoodWeek.MarkView(mark: FoodWeek.mark(cell, foodDays: foodDays, today: today))
                    } else {
                        Circle().fill(band.map { Theme.color(.band($0)) } ?? .clear).frame(width: 6, height: 6)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .top)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Format.dayTitle(cell, today: today))
            .accessibilityValue(foodDays.map { FoodWeek.mark(cell, foodDays: $0, today: today).words }
                ?? band.map { "Recovery \(ScoreSummary.bandWord($0).lowercased())" } ?? "No data")
            .accessibilityAddTraits(selected ? .isSelected : [])
        } else if let cell {
            Text(verbatim: "\(cell.day)").font(Theme.number(15, weight: .regular)).foregroundStyle(Theme.text2.opacity(0.4))
                .frame(height: 34)
                .frame(maxWidth: .infinity, minHeight: 50, alignment: .top)
                .accessibilityHidden(true)
        } else {
            Color.clear.frame(height: 50).frame(maxWidth: .infinity)
        }
    }
}

/// What a day's page reloads for.
struct DayLoad: Equatable {
    let day: Day
    let revision: Int
    var writes = 0
}

extension Binding where Value == Day? {
    /// The chosen day, or today while none is chosen, so a page left open overnight moves on.
    var orToday: Binding<Day> {
        Binding<Day>(get: { wrappedValue ?? Day(.now) }, set: { wrappedValue = $0 == Day(.now) ? nil : $0 })
    }
}
