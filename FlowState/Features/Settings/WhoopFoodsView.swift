import SwiftUI

/// Settings' import of saved foods from a WHOOP database export (option 2A): what the file holds,
/// what is skipped, the first few foods, and one button that adds the rest to My foods.
struct WhoopFoodsView: View {
    let data: ScreenData
    /// Called with what was added, for Settings' note.
    let added: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var plan: WhoopFoods.Plan?
    @State private var problem: String?
    @State private var adding = false

    private static let shown = 5

    private var rule: some View { Rectangle().fill(Theme.line).frame(height: 1) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let plan { found(plan) } else { start }
                    if let problem {
                        Text(problem).font(Theme.font(13)).foregroundStyle(Theme.red).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle("From WHOOP")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(adding) }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.data]) { read($0) }
        .task {
            // Files opens once the sheet is up.
            try? await Task.sleep(for: .milliseconds(450))
            if plan == nil { picking = true }
        }
    }

    private var start: some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(footer: "Only saved foods come across, with calories, protein, carbs, fat and fibre. Meals and the diary stay in WHOOP.",
                  flush: true) {
                RowView(item: RowItem("1. In WHOOP", sub: "Settings, Your data, Export the database"))
                rule
                RowView(item: RowItem("2. Save to Files", sub: "Then choose that file here"))
            }
            mainButton("Choose the file") { picking = true }
        }
    }

    private func found(_ plan: WhoopFoods.Plan) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Panel(footer: WhoopFoods.skipped(plan), flush: true) {
                RowView(item: RowItem(WhoopFoods.title(plan),
                                      sub: "Name, brand, category and serving, with calories, protein, carbs, fat and fibre. Meals and the diary are not imported."))
            }
            if plan.add.isEmpty {
                Text("Nothing new to add: every food in this file is already in My foods.")
                    .font(Theme.font(15)).foregroundStyle(Theme.text2)
            } else {
                Panel(plan.add.count > Self.shown ? "First of \(plan.add.count)" : nil,
                      footer: "Per one of the food\u{2019}s own units when WHOOP had one (a link, a scoop), else per 100 g or 100 ml. Those units come along, so a food logs in them or in grams. Each food can be edited or deleted in My foods afterwards.", flush: true) {
                    ForEach(Array(plan.add.prefix(Self.shown).enumerated()), id: \.element.id) { index, food in
                        if index > 0 { rule }
                        RowView(item: RowItem(food.name, sub: WhoopFoods.line(food),
                                              value: WhoopFoods.listed(food).nutrients.energy.map { Format.number($0) },
                                              unit: food.nutrientsPerBase.energy == nil ? nil : "kcal"))
                    }
                }
                mainButton(adding ? "Adding…" : WhoopFoods.button(plan)) { add(plan) }
                    .disabled(adding)
            }
        }
    }

    private func mainButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.font(16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Theme.accent))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.black)
    }

    private func read(_ result: Result<URL, Error>) {
        switch result {
        case let .success(url):
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            do {
                plan = try data.whoopFoodPlan(url)
                problem = nil
            } catch {
                problem = error.localizedDescription
            }
        case let .failure(error):
            problem = "No file was opened: \(error.localizedDescription)"
        }
    }

    private func add(_ plan: WhoopFoods.Plan) {
        adding = true
        if data.addFoods(plan.add) {
            Haptics.tick()
            added(WhoopFoods.added(plan))
            dismiss()
        } else {
            problem = data.error ?? "The foods couldn't be added."
            adding = false
        }
    }
}
