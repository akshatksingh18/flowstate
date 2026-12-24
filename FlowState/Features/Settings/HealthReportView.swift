import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct HealthReportView: View {
    let data: ScreenData
    let sync: HealthSync
    @Environment(\.dismiss) private var dismiss
    @State private var options = HealthReport.Options()
    @State private var report: HealthReport?
    @State private var saving = false
    @State private var notice: String?

    var body: some View {
        NavigationStack {
            Form {
                if let report {
                    Section {
                        // The notes wrap; the tables keep one line a row and scroll sideways.
                        let parts = report.sections
                        Text(parts.notes).fixedSize(horizontal: false, vertical: true)
                        ScrollView(.horizontal) { Text(parts.tables).fixedSize() }
                    } header: { Text("Exact file contents") }
                        .font(.system(.footnote, design: .monospaced))
                        .listRowBackground(Theme.surface)
                } else {
                    Section("Through yesterday") {
                        Picker("Days", selection: $options.days) {
                            ForEach([7, 28, 90], id: \.self) { Text("\($0) days").tag($0) }
                        }.pickerStyle(.segmented)
                        Toggle("Sleep, heart and recovery", isOn: $options.nights)
                        Toggle("Activity and strain", isOn: $options.activity)
                        Toggle("Strength training", isOn: $options.lifting)
                        Toggle("Logged nutrition", isOn: $options.nutrition)
                        Toggle("Weight", isOn: $options.weight)
                        Toggle("Include calendar dates", isOn: $options.dates)
                    }.tint(Theme.accent).listRowBackground(Theme.surface)
                    Section {
                        Text("Daily totals and averages. No names, notes, photos, food names, locations or account details.")
                        Text("The text is unencrypted and may identify you. Review it before sharing. FlowState does not upload it.")
                    }.font(.footnote).listRowBackground(Theme.surface)
                    Button {
                        notice = nil
                        guard let result = data.healthReport(options, sync: sync, today: Day(DemoMode.now)) else { return }
                        guard result.populated > 0 else {
                            notice = "No recorded values for this selection. Try another range or category."
                            return
                        }
                        report = result
                    } label: {
                        Text("Preview report").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent).controlSize(.large).tint(Theme.accent).foregroundStyle(Theme.page)
                    .disabled(!options.selected)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    if let notice { Text(notice).font(.footnote).listRowBackground(Color.clear) }
                    if let error = data.error { Text(error).foregroundStyle(Theme.red) }
                }
            }
            .flowPage()
            .onChange(of: options) { notice = nil }
            .task {
                if DemoMode.page == "report-preview" {
                    report = data.healthReport(options, sync: sync, today: Day(DemoMode.now))
                }
            }
            .navigationTitle(report == nil ? "Export health trends" : "Preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if report != nil {
                    ToolbarItem(placement: .cancellationAction) { Button("Edit") { report = nil; notice = nil } }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    if let report {
                        if let notice { Text(notice).font(.footnote) }
                        Text("Sensitive plain text · Copy expires in 5 minutes on this device.").font(.caption)
                        HStack {
                            Button("Copy", systemImage: "doc.on.doc") {
                                UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: report.text]],
                                    options: [.localOnly: true, .expirationDate: Date.now.addingTimeInterval(300)])
                                notice = "Copied on this device."
                            }.buttonStyle(.bordered)
                            Button("Save file", systemImage: "square.and.arrow.down") { saving = true }
                                .buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                        }.controlSize(.large)
                    }
                }.padding(.horizontal).padding(.bottom, 8).frame(maxWidth: .infinity).background(Theme.page)
            }
            .fileExporter(isPresented: $saving, document: report.map { TextReport(text: $0.text) },
                          contentType: .plainText, defaultFilename: "FlowState-trends.txt") { result in
                switch result {
                case .success: notice = "Saved to Files."
                case .failure: notice = "Couldn’t save the report. Check the folder and try again."
                }
            }
        }.modifier(PrivateSheet())
    }

    private struct TextReport: FileDocument {
        static let readableContentTypes: [UTType] = [.plainText]
        let text: String
        init(text: String) { self.text = text }
        init(configuration: ReadConfiguration) throws {
            guard let bytes = configuration.file.regularFileContents, let value = String(data: bytes, encoding: .utf8)
            else { throw CocoaError(.fileReadCorruptFile) }
            text = value
        }
        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(text.utf8))
        }
    }
}
