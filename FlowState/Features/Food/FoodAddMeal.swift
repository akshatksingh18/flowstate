import SwiftUI

/// The add-food sheet reading its search text as a whole meal ("2 eggs, toast"), or as calories
/// alone for a quick add, with the meal's rows and its log bar.
extension FoodAddView {
    /// The search text read as a meal; nil while it is a plain search or only calories.
    var reading: MealSentence.Reading? {
        typedEnergy == nil ? MealSentence.read(query, choices, answers: answers) : nil
    }

    /// kcal when the search is only an energy, offered as a quick add.
    var typedEnergy: Double? {
        QuickAddForm.typedEnergy(query, units: data.preferences.units)
    }

    func sentenceSection(_ reading: MealSentence.Reading) -> some View {
        Section {
            if let question = reading.question {
                Button {
                    searching = false
                    changing = question
                } label: {
                    Label("Resolve “" + question.name + "”", systemImage: "questionmark.circle")
                }
                .listRowBackground(Theme.surface)
            }
            MealSentenceRows(
                reading: reading, units: data.preferences.units,
                open: { changing = $0 },
                pick: { settle($0, as: $1) },
                choose: { changing = $0 },
                newFood: { item in
                    path.append(.newFood(Food(name: MealSentenceModel.draftName(item), nutrientsPerBase: Nutrients()), .manual))
                    answering = item
                },
                scan: { item in
                    answering = item
                    scanning = true
                },
                leaveOut: { answers[$0.id] = MealSentence.Answer(leftOut: true) }
            )
        } footer: {
            Text("Saved drafts stay out of your diary and Apple Health until you log the meal.").foregroundStyle(Theme.text2)
        }
    }

    /// The word in the sentence means this food from now on.
    func settle(_ item: MealSentence.Item, as food: Food) {
        answers[item.id] = nil
        if data.remember(item.key, as: food) { Haptics.tick() } else { Haptics.refused() }
    }

    func mealBar(_ reading: MealSentence.Reading) -> some View {
        let units = data.preferences.units
        return VStack(spacing: 10) {
            if reading.total.energy != nil {
                SideBySide(alignment: .firstTextBaseline) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(energy(reading.total)).font(Theme.number(20, weight: .bold))
                        Text(units.energyName).font(Theme.font(13)).foregroundStyle(Theme.text2)
                    }
                    SideGap()
                    if let after = MealSentenceModel.after(reading.total, left: leftNow.kcal, units: units) {
                        Text(after).font(Theme.font(13)).foregroundStyle(Theme.text2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
            HStack {
                Text((reading.slot ?? slot).title + " · " + Format.shortDate(day)).font(.subheadline)
                Spacer()
                Button(mealDraft == nil ? "Save draft" : "Update draft") {
                    let draft = MealDraft(id: mealDraft?.id ?? UUID(), day: day, slot: slot, text: query,
                                          reading: reading, answers: answers)
                    if data.saveDraft(draft, replacing: mealDraft) { dismiss() }
                }
            }
            Button { logMeal(reading) } label: {
                Text(reading.isReady ? MealSentenceModel.logTitle(reading) : "Answer the question above")
                    .font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 36)
            }
            .buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            .foregroundStyle(reading.isReady ? Theme.page : Theme.text2)
            .disabled(!reading.isReady)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(PanelSurface())
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 8)
    }

    func logMeal(_ reading: MealSentence.Reading) {
        guard data.log(reading, slot: slot, on: day, draft: mealDraft) != nil else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        mealDraft = nil
        query = ""
        searching = false
    }
}
