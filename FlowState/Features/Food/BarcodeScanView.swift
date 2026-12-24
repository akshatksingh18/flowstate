import SwiftUI
import Vision
import VisionKit

/// The camera barcode scanner (VisionKit's data scanner, on the device only). It hands back the
/// first code with a valid check digit (EAN-8, EAN-13 and UPC-A, ITF-14); the camera image never
/// leaves the scanner.
struct BarcodeScanView: View {
    let onCode: (String) -> Void
    let onType: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.page.ignoresSafeArea()
                if let unavailable {
                    Text(unavailable).font(Theme.font(15)).foregroundStyle(Theme.text2).multilineTextAlignment(.center).padding(32)
                } else {
                    CameraScanner(onCode: onCode, onFailure: { failure = $0 }).ignoresSafeArea()
                }
            }
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 10) {
                    if let failure { Text(failure).font(.caption).foregroundStyle(Theme.red) }
                    Button(action: onType) {
                        Text("Type it in instead").font(Theme.font(16, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent).foregroundStyle(Theme.page)
                }
                .padding(Theme.gutter)
            }
            .navigationTitle("Scan barcode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }

    /// Why the scanner can't run here, or nil when it can.
    private var unavailable: String? {
        if !DataScannerViewController.isSupported { return "This iPhone can't scan barcodes with the camera." }
        if !DataScannerViewController.isAvailable {
            return "The camera isn't available. Allow FlowState to use it in Settings → Privacy & Security → Camera."
        }
        return nil
    }
}

private struct CameraScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    let onFailure: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.ean8, .ean13, .itf14])],
            qualityLevel: .balanced, recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        guard !scanner.isScanning, !context.coordinator.found else { return }
        do {
            try scanner.startScanning()
        } catch {
            onFailure("The scanner couldn't start: \(error.localizedDescription)")
        }
    }

    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        private(set) var found = false

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !found else { return }
            for item in addedItems {
                guard case .barcode(let barcode) = item, let code = barcode.payloadStringValue,
                      OpenFoodFacts.isValidBarcode(code) else { continue }
                found = true
                dataScanner.stopScanning()
                onCode(code)
                return
            }
        }
    }
}
