import SwiftUI

/// Every weigh-in by week with the week's average. The day's first is its weight; later ones say
/// they are not counted. Tap one to correct it, swipe to delete; Apple Health follows.
struct WeighInsView: View {
    let data: ScreenData

    @State private var sections: [BodyModel.WeighInSection] = []
    @State private var readings: [WeightReading] = []
    @State private var correcting: WeightReading?

    var body: some View {
        List {
            ForEach(sections.indices, id: \.self) { index in
                let section = sections[index]
                Section {
                    ForEach(section.rows, id: \.reading.id) { row in
                        Button { correcting = row.reading } label: {
                            RowView(item: RowItem(row.label, sub: row.sub, value: row.value, unit: row.unit))
                                .opacity(row.counts ? 1 : 0.7)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(RowView.listInsets)
                        .swipeActions {
                            Button(role: .destructive) { data.deleteWeight(row.reading.id) } label: { Label("Delete", systemImage: "trash") }
                        }
                    }
                } header: {
                    HStack {
                        Text(section.title)
                        Spacer()
                        Text(section.mean).font(.caption).foregroundStyle(Theme.text2)
                    }
                } footer: {
                    if index == sections.count - 1 {
                        Text("Tap one to correct it, swipe to delete; Apple Health follows.").foregroundStyle(Theme.text2)
                    }
                }
                .listRowBackground(Theme.surface)
            }
            if let error = data.error {
                Text(error).font(.caption).foregroundStyle(Theme.red).listRowBackground(Color.clear)
            }
        }
        .listGutter()
        .tabPage()
        .navigationTitle("Weigh-ins")
        .navigationBarTitleDisplayMode(.inline)
        .overlay {
            if sections.isEmpty { Text("No weigh-ins yet. Log one on the Body page.").foregroundStyle(Theme.text2) }
        }
        .task(id: data.revision) {
            readings = data.weighIns()
            sections = BodyModel.weighIns(readings, today: Day(.now), weekday: data.preferences.weekday, unit: data.preferences.massUnit)
        }
        .sheet(item: $correcting) { reading in
            WeighInView(data: data, last: nil, correcting: reading) { correcting = nil }
                .presentationDetents([.medium, .large])
        }
    }
}
