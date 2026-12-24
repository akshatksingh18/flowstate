import SwiftUI
import VisionKit

/// Reads a nutrition label with the camera (VisionKit's live text, on the phone only), then hands
/// its numbers to the new-food form to check. The camera image never leaves the scanner.
struct LabelScanView: View {
    let onRead: (LabelReading) -> Void
    let onType: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var pieces: [LabelReader.Piece] = []
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.page.ignoresSafeArea()
                if let unavailable {
                    Text(unavailable).font(Theme.font(15)).foregroundStyle(Theme.text2).multilineTextAlignment(.center).padding(32)
                } else {
                    LabelCamera(onPieces: { pieces = $0 }, onFailure: { failure = $0 }).ignoresSafeArea()
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    Text(failure ?? "Fill the screen with the nutrition table, held flat.")
                        .font(Theme.font(14)).foregroundStyle(failure == nil ? Theme.text : Theme.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(Theme.page.opacity(0.8)))
                    Button(action: read) {
                        Text("Read label").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).foregroundStyle(pieces.isEmpty ? Theme.text2 : Theme.page)
                    .disabled(pieces.isEmpty)
                    Button(action: onType) {
                        Text("Type it in instead").font(Theme.font(15, weight: .semibold)).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .foregroundStyle(Theme.accent)
                }
                .padding(Theme.gutter)
            }
            .navigationTitle("Scan label")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func read() {
        guard let reading = LabelReader.read(LabelReader.rows(pieces)) else {
            failure = "No nutrition numbers yet. Move closer so the table fills the screen."
            Haptics.refused()
            return
        }
        Haptics.saved()
        onRead(reading)
    }

    /// Why the scanner can't run here, or nil when it can.
    private var unavailable: String? {
        if !DataScannerViewController.isSupported { return "This iPhone can't read labels with the camera." }
        if !DataScannerViewController.isAvailable {
            return "The camera isn't available. Allow FlowState to use it in Settings → Privacy & Security → Camera."
        }
        return nil
    }
}

private struct LabelCamera: UIViewControllerRepresentable {
    let onPieces: ([LabelReader.Piece]) -> Void
    let onFailure: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPieces: onPieces) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .accurate, recognizesMultipleItems: true, isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        guard !scanner.isScanning else { return }
        do {
            try scanner.startScanning()
        } catch {
            onFailure("The camera couldn't start: \(error.localizedDescription)")
        }
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onPieces: ([LabelReader.Piece]) -> Void

        init(onPieces: @escaping ([LabelReader.Piece]) -> Void) {
            self.onPieces = onPieces
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            onPieces(Self.pieces(allItems))
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            onPieces(Self.pieces(allItems))
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            onPieces(Self.pieces(allItems))
        }

        /// Each line of text with where it sits; a block of several lines is shared out evenly.
        private static func pieces(_ items: [RecognizedItem]) -> [LabelReader.Piece] {
            items.flatMap { item -> [LabelReader.Piece] in
                guard case .text(let text) = item else { return [] }
                let corners = [text.bounds.topLeft, text.bounds.topRight, text.bounds.bottomLeft, text.bounds.bottomRight]
                guard let left = corners.map(\.x).min(), let top = corners.map(\.y).min(), let bottom = corners.map(\.y).max() else {
                    return []
                }
                let lines = text.transcript.split(whereSeparator: \.isNewline).map(String.init)
                guard !lines.isEmpty else { return [] }
                let height = Double(bottom - top) / Double(lines.count)
                return lines.enumerated().map { index, line in
                    LabelReader.Piece(text: line, x: Double(left), y: Double(top) + height * (Double(index) + 0.5), height: height)
                }
            }
        }
    }
}
