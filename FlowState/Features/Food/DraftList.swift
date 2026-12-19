import SwiftUI

struct DraftList: View {
    let data: ScreenData
    let drafts: [MealDraft]
    let resume: (MealDraft) -> Void
    @State private var deleting: MealDraft?

    var body: some View {
        DetailSection("Meal drafts (\(drafts.count))", symbol: "doc.text", expanded: DemoMode.page == "meal-drafts") {
            ForEach(drafts) { draft in
                HStack {
                    Button {
                        resume(draft)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(draft.slot.title + " · " + Format.shortDate(draft.day))
                            Text(data.preferences.quiet ? "Resume draft" : draft.text)
                                .lineLimit(2).foregroundStyle(Theme.text2).font(.subheadline)
                        }
                    }
                    Spacer()
                    Button("Discard", systemImage: "trash", role: .destructive) { deleting = draft }
                        .labelStyle(.iconOnly).frame(minWidth: 44, minHeight: 44)
                }
            }
            Text("Not logged yet. Resume opens the original date.").font(.footnote).foregroundStyle(Theme.text2)
        }
        .confirmationDialog("Discard this draft?", isPresented: Binding(get: { deleting != nil },
            set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { draft in
            Button("Discard", role: .destructive) { data.discardDraft(draft.id) }
        }
    }
}
