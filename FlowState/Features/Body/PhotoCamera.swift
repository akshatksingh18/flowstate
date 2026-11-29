import AVFoundation
import Observation
import SwiftUI

/// FlowState's own camera for progress photos: a capture session with one photo output,
/// front or back. Pictures come back as data for `ProgressPhotoEncoder`; nothing goes to the
/// photo library. The front camera's photos are mirrored like its preview, so last time's
/// outline lines up.
@MainActor
@Observable
final class PhotoCamera: NSObject {
    enum Status: Equatable {
        case starting, ready, denied, unavailable
    }

    private(set) var status: Status = .starting
    private(set) var position: AVCaptureDevice.Position = .front

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private let queue = DispatchQueue(label: "flowstate.camera")
    @ObservationIgnored private var pending: CheckedContinuation<Data?, Never>?

    func start() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                status = .denied
                return
            }
        default:
            status = .denied
            return
        }
        configure(position)
    }

    func flip() {
        configure(position == .front ? .back : .front)
    }

    func stop() {
        let session = session
        queue.async { session.stopRunning() }
    }

    /// Takes one photo; nil when it failed.
    func capture() async -> Data? {
        guard status == .ready, pending == nil else { return nil }
        return await withCheckedContinuation { continuation in
            pending = continuation
            output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    private func configure(_ position: AVCaptureDevice.Position) {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device)
        else {
            status = .unavailable
            return
        }
        session.beginConfiguration()
        session.sessionPreset = .photo
        for old in session.inputs { session.removeInput(old) }
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            status = .unavailable
            return
        }
        session.addInput(input)
        if session.outputs.isEmpty, session.canAddOutput(output) { session.addOutput(output) }
        if let connection = output.connection(with: .video) {
            if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = position == .front
            }
        }
        session.commitConfiguration()
        self.position = position
        let session = session
        queue.async { if !session.isRunning { session.startRunning() } }
        status = .ready
    }
}

extension PhotoCamera: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        Task { @MainActor in
            self.pending?.resume(returning: data)
            self.pending = nil
        }
    }
}

/// The live camera picture, filling its frame, upright in portrait. `position` and `ready`
/// re-apply the rotation when the session's connection changes.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let position: AVCaptureDevice.Position
    let ready: Bool

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview?.session = session
        view.preview?.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {
        if let connection = view.preview?.connection, connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }
    }
}
