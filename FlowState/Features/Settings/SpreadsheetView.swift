import SwiftUI

/// Settings' spreadsheet export: the six CSV files with their row counts, shared together as one
/// zip. The zip is removed when the sheet closes.
struct SpreadsheetView: View {
    let data: ScreenData

    @Environment(\.dismiss) private var dismiss
    @State private var sheet: Spreadsheet?
    @State private var zip: URL?
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Panel(footer: "Not encrypted, and photos are left out. To move FlowState to another iPhone, use the encrypted backup.",
                          flush: true) {
                        if let sheet {
                            ForEach(Array(sheet.files.enumerated()), id: \.element.name) { index, file in
                                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                                RowView(item: RowItem(file.name, sub: Self.about(file.name), value: Format.number(Double(file.rows.count)),
                                                      unit: file.rows.count == 1 ? "row" : "rows"))
                            }
                        } else {
                            ProgressView().frame(maxWidth: .infinity, minHeight: 88)
                        }
                    }
                    if let zip {
                        ShareLink(item: zip) {
                            Label("Share all \(sheet?.files.count ?? 0) as a zip", systemImage: "square.and.arrow.up").font(Theme.font(16, weight: .semibold))
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(Capsule().fill(Theme.accent))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.black)
                        Text(zip.lastPathComponent).font(Theme.font(13)).foregroundStyle(Theme.text2)
                            .frame(maxWidth: .infinity)
                    }
                    if let problem {
                        Text(problem).font(Theme.font(13)).foregroundStyle(Theme.red).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }
            .flowPage()
            .navigationTitle("Export as spreadsheet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
        }
        .task { make() }
        .onDisappear { SpreadsheetZip.clear() }
    }

    private func make() {
        guard let made = data.spreadsheet() else {
            problem = data.error ?? "Your logs couldn't be read."
            return
        }
        sheet = made
        do {
            zip = try SpreadsheetZip.make(made, named: Spreadsheet.name(on: Day(DemoMode.now)))
        } catch {
            problem = "The zip couldn't be made: \(error.localizedDescription)"
        }
    }

    private static func about(_ name: String) -> String {
        switch name {
        case "food.csv": "Every food logged, with its nutrients"
        case "weights.csv": "Every weigh-in, in the unit typed"
        case "measurements.csv": "Tape, one row per site"
        case "tags.csv": "Each night's tags you tapped or dropped"
        case "water.csv": "Every glass of water added, in ml"
        default: "Every set, warm-ups marked"
        }
    }
}
