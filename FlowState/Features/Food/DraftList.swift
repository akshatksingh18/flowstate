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
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(Rectangle())
                    }
                    Button(role: .destructive) { deleting = draft } label: {
                        Image(systemName: "trash").foregroundStyle(Theme.red)
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Discard")
                }
            }
            Text("Not logged yet. Tap one to go on with it, on its own date.").font(.footnote).foregroundStyle(Theme.text2)
        }
        .confirmationDialog("Discard this draft?", isPresented: Binding(get: { deleting != nil },
            set: { if !$0 { deleting = nil } }), titleVisibility: .visible, presenting: deleting) { draft in
            Button("Discard", role: .destructive) { data.discardDraft(draft.id) }
        }
    }
}
