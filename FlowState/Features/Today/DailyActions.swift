import SwiftUI

extension TodayView {
    var dateHeader: some View {
        VStack(spacing: 4) {
            HStack {
                DayControl(day: $chosenDay.orToday, history: sync.history, weekday: data.preferences.weekday, showsDate: true)
                Button { showDates.toggle() } label: {
                    Image(systemName: showDates ? "chevron.up" : "calendar")
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel(showDates ? "Hide this week" : "Show this week")
            }
            if showDates {
                PlanStrip(day: $chosenDay.orToday, preferences: data.preferences) { schedule = true }
            }
        }
    }

    func singleDay(_ task: Preferences.SingleTask) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Just for today").font(Theme.display(32))
            if data.preferences.singleTaskDone == true {
                Label(task.rawValue + " · Done", systemImage: "checkmark.circle.fill")
                Button("Undo checkmark") { data.setPreferences { $0.singleTaskDone = false } }
            } else {
                Button {
                    switch task {
                    case .meal: addingFood = true
                    case .walk: _ = data.startTreadmill(.walk)
                    case .journal: path.append(Page.journal)
                    }
                } label: {
                    Label(task == .walk ? "Start treadmill walk" : task.rawValue,
                          systemImage: task == .walk ? "figure.walk" : task == .meal ? "fork.knife" : "book")
                        .font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                        .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.page)
                }
                Button("Mark done", systemImage: "checkmark") { data.setPreferences { $0.singleTaskDone = true } }
            }
            Text("Checkmarks stay here. Your regular plan returns tomorrow.").font(.footnote).foregroundStyle(Theme.text2)
            HStack {
                Button("Change task") { chooseTask = true }
                Spacer()
                Button("Full day") { data.setPreferences { $0.simplify(nil, on: day) } }
            }
        }.padding(.vertical, 8)
    }
}

struct FirstTaskPicker<Connect: View>: View {
    let data: ScreenData
    let meal: () -> Void
    let train: () -> Void
    let weight: () -> Void
    @ViewBuilder let connect: () -> Connect
    @State private var choice = Choice.meal
    private enum Choice: String, CaseIterable {
        case meal = "Log a meal", train = "Start a workout", weight = "Weigh in", health = "Connect Apple Health"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Where would you like to start?").font(Theme.display(32))
            ForEach(Choice.allCases, id: \.self) { option in
                Button { choice = option } label: {
                    HStack {
                        Text(option.rawValue)
                        Spacer()
                        Image(systemName: choice == option ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(choice == option ? Theme.accent : Theme.text2)
                    }.padding(.horizontal).frame(minHeight: 52)
                        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain).accessibilityAddTraits(choice == option ? .isSelected : [])
            }
            if choice == .health { connect() }
            else {
                Button {
                    guard data.setPreferences({ prefs in
                        prefs.skippedSetup = true
                        prefs.openingFocus = choice == .meal ? .food : choice == .train ? .train : .auto
                        if choice == .weight { prefs.bodyStart = .weight }
                    }) else { return }
                    switch choice {
                    case .meal: meal()
                    case .train: train()
                    case .weight: weight()
                    case .health: break
                    }
                } label: {
                    Text(choice.rawValue).font(.headline).frame(maxWidth: .infinity, minHeight: 52)
                        .background(Theme.accent, in: Capsule()).foregroundStyle(Theme.page)
                }
            }
            Button("Continue without a Watch") { data.setPreferences { $0.skippedSetup = true } }
            Text("Change your focus later in Settings.").font(.footnote).foregroundStyle(Theme.text2)
        }
    }
}
