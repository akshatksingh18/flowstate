import SwiftUI

/// Today's Last night card (That night on an earlier day): tags from what you logged, dashed with
/// their time, and tags to tap, with a drinks count for Alcohol. Each tap saves with Undo.
struct LastNightCard: View {
    let data: ScreenData
    let tags: LastNightTags
    let isToday: Bool
    /// Today's own card goes at noon; the Log menu's stays.
    var closesAtNoon = true
    @Binding var toast: UndoToast?
    /// Called after a tap, so today's card stays open once something is tagged.
    let tapped: () -> Void

    @State private var adding = false
    @State private var newTag = ""

    var body: some View {
        Panel(isToday ? "Last night" : "That night", trailing: isToday && closesAtNoon ? "until noon" : nil, footer: tags.footer) {
            VStack(alignment: .leading, spacing: 10) {
                if !tags.autos.isEmpty {
                    Text("From what you logged").font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                    ChipRow {
                        ForEach(tags.autos, id: \.name) { auto in autoChip(auto) }
                    }
                    Text("Anything else?").font(Theme.font(13.5)).foregroundStyle(Theme.text2).padding(.top, 4)
                } else {
                    Text("Anything that might show in \(isToday ? "last night's" : "that night's") numbers?")
                        .font(Theme.font(13.5)).foregroundStyle(Theme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                ChipRow {
                    ForEach(tags.chips, id: \.name) { chip in tagChip(chip) }
                    Button { adding = true } label: {
                        Label("Add a tag", systemImage: "plus").font(Theme.font(14, weight: .medium)).foregroundStyle(Theme.accent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 40)
                            .background(Capsule().fill(Theme.track))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if let drinks = tags.drinks { drinksRow(drinks) }
            }
        }
        .alert("Add a tag", isPresented: $adding) {
            TextField("A new supplement, a hot room", text: $newTag)
            Button("Add") { add() }
            Button("Cancel", role: .cancel) { newTag = "" }
        } message: {
            Text("It joins the card for every night and tags this one.")
        }
    }

    private func tagChip(_ chip: LastNightTags.Chip) -> some View {
        Button { toggle(chip.name) } label: {
            Text(tags.label(chip)).font(Theme.font(14, weight: .medium))
                .foregroundStyle(chip.isOn ? Theme.accent : Theme.text)
                .padding(.horizontal, 12)
                .frame(minHeight: 40)
                .background(Capsule().fill(chip.isOn ? Theme.accent.opacity(0.22) : Theme.track))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chip.isOn ? .isSelected : [])
        .accessibilityHint(chip.isOn ? "Removes the tag" : "Tags this night")
        .contextMenu {
            if chip.isOwn {
                Button("Take off the card", systemImage: "minus.circle", role: .destructive) { remove(chip.name) }
            }
        }
    }

    private func autoChip(_ auto: LastNightTags.Auto) -> some View {
        Button { drop(auto.name) } label: {
            HStack(spacing: 6) {
                Text(TagName.shown(auto.name)).strikethrough(auto.isDropped)
                if let detail = auto.detail { Text(detail).font(Theme.font(12.5)).foregroundStyle(Theme.text2) }
            }
            .font(Theme.font(14, weight: .medium))
            .foregroundStyle(auto.isDropped ? Theme.text2 : Theme.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 40)
            .background(Capsule().strokeBorder(Theme.text2.opacity(auto.isDropped ? 0.3 : 0.7), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(TagName.shown(auto.name) + (auto.isDropped ? ", dropped" : ""))
        .accessibilityValue(auto.detail ?? "")
        .accessibilityHint(auto.isDropped ? "Counts it for this night again" : "Drops it for this night")
    }

    private func drinksRow(_ drinks: Int) -> some View {
        HStack(spacing: 12) {
            Text("Drinks").font(Theme.font(15))
            Spacer(minLength: 0)
            StepButton(symbol: "minus", name: "One fewer drink") { setDrinks(drinks - 1) }
                .disabled(drinks <= 1)
            Text("\(drinks)").font(Theme.font(17, weight: .semibold)).monospacedDigit().frame(minWidth: 28)
                .accessibilityLabel("\(drinks) drink\(drinks == 1 ? "" : "s")")
            StepButton(symbol: "plus", name: "One more drink") { setDrinks(drinks + 1) }
                .disabled(drinks >= TagName.maximumDrinks)
        }
        .padding(.top, 4)
    }

    // MARK: Writes

    private func toggle(_ name: String) {
        let isOn = tags.chips.first { $0.name == name }?.isOn ?? false
        save(isOn ? "\(name) removed" : "\(name) tagged") { $0.toggle(name) }
    }

    private func drop(_ name: String) {
        let isDropped = tags.autos.first { $0.name == name }?.isDropped ?? false
        save(TagName.shown(name) + (isDropped ? " counted again" : " dropped for this night")) { $0.toggleDropped(name) }
    }

    private func setDrinks(_ count: Int) {
        guard data.changeTags(on: tags.day, now: DemoMode.now, { $0.setDrinks(count) }) != nil else {
            Haptics.refused()
            return
        }
        Haptics.tick()
    }

    private func save(_ text: String, _ edit: (inout NightTags) -> Void) {
        guard let undo = data.changeTags(on: tags.day, now: DemoMode.now, edit) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        tapped()
        toast = UndoToast(text: text, undo: undo)
    }

    private func add() {
        let typed = newTag
        newTag = ""
        guard let name = data.addOwnTag(typed) else {
            Haptics.refused()
            data.report("That tag is empty, longer than \(TagName.maximumLength) letters or already on the card.")
            return
        }
        save("\(name) tagged") { if !$0.tapped.contains(name) { $0.toggle(name) } }
    }

    private func remove(_ name: String) {
        guard let undo = data.removeOwnTag(name, night: tags.day, now: DemoMode.now) else {
            Haptics.refused()
            return
        }
        Haptics.saved()
        toast = UndoToast(text: "\(name) taken off the card", undo: undo)
    }
}
