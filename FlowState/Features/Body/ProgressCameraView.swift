import SwiftUI

/// Progress photos with FlowState's own camera: front, side and back in turn, last time's photo
/// of the same pose faint on top for the same framing. Each is checked, then kept only in
/// FlowState, re-encoded without metadata.
struct ProgressCameraView: View {
    let data: ScreenData
    /// The photos before this session, for the outlines.
    let photos: [ProgressPhoto]
    let onDone: () -> Void

    @State private var camera = PhotoCamera()
    @State private var pose: PhotoPose = .front
    @State private var taken: Set<PhotoPose> = []
    @State private var captured: Data?
    @State private var preview: CGImage?
    @State private var timer = false
    @State private var countdown: Int?
    @State private var working = false
    @State private var failure: String?

    private static let timerSeconds = 10

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                viewfinder
                poses
                controls
                Text(failure ?? data.error ?? "Front, side, back in turn. Photos stay in FlowState, re-encoded without location or camera data, never in the photo library.")
                    .font(.caption)
                    .foregroundStyle(failure != nil || data.error != nil ? Theme.red : Theme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.gutter)
            .flowPage()
            .navigationTitle("Progress photos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(taken.isEmpty ? "Cancel" : "Done", action: onDone) }
            }
            .task { await camera.start() }
            .onDisappear { camera.stop() }
        }
    }

    private var ghost: ProgressPhoto? { BodyProgress.photo(pose, onOrBefore: Day(.now), in: photos) }

    private var viewfinder: some View {
        ZStack {
            Rectangle().fill(Theme.surfaceHigh)
            switch camera.status {
            case .ready:
                if let preview {
                    Image(decorative: preview, scale: 1).resizable().scaledToFill()
                } else {
                    CameraPreview(session: camera.session, position: camera.position, ready: true)
                    if let ghost { PhotoThumbnail(photo: ghost, maxPixels: 1200).opacity(0.3).allowsHitTesting(false) }
                }
            case .starting:
                ProgressView()
            case .denied:
                Text("FlowState can't use the camera. Allow it in Settings › FlowState › Camera.")
                    .multilineTextAlignment(.center).foregroundStyle(Theme.text2).padding()
            case .unavailable:
                Text("No camera is available.").foregroundStyle(Theme.text2)
            }
            if let countdown {
                Text("\(countdown)").font(Theme.fixedNumber(72, weight: .bold)).shadow(radius: 6)
            }
        }
        .aspectRatio(3 / 4, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay(alignment: .bottom) {
            Text(hint).font(Theme.font(13, weight: .semibold))
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Capsule().fill(.black.opacity(0.6)))
                .padding(10)
        }
    }

    private var hint: String {
        if preview != nil { return "\(pose.name) · keep it or take it again" }
        guard let ghost else { return "\(pose.name) · no earlier photo to line up with" }
        return "\(pose.name) · line up with \(Format.shortDate(ghost.day))'s outline"
    }

    private var poses: some View {
        HStack(spacing: 8) {
            ForEach(PhotoPose.allCases, id: \.self) { item in
                Button {
                    pose = item
                } label: {
                    Text(taken.contains(item) ? "\(item.name) ✓" : item.name)
                        .font(Theme.font(13, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(Capsule().fill(item == pose ? Theme.accent.opacity(0.22) : Theme.surfaceHigh))
                        .foregroundStyle(item == pose ? Theme.accent : Theme.text)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item == pose ? .isSelected : [])
            }
        }
        .disabled(preview != nil || countdown != nil || working)
    }

    @ViewBuilder
    private var controls: some View {
        if preview != nil {
            HStack(spacing: 8) {
                wide("Retake", solid: false) {
                    captured = nil
                    preview = nil
                }
                wide("Keep", solid: true, action: keep)
            }
            .disabled(working)
        } else {
            HStack(spacing: 20) {
                Button { timer.toggle() } label: {
                    Label(timer ? "\(Self.timerSeconds) s" : "Timer", systemImage: "timer")
                        .font(Theme.font(13, weight: .semibold))
                        .foregroundStyle(timer ? Theme.accent : Theme.text)
                        .frame(width: 80, height: 44)
                }
                Button(action: shoot) {
                    Circle().stroke(Theme.text, lineWidth: 4).frame(width: 68, height: 68)
                        .overlay(Circle().fill(Theme.text).padding(7))
                }
                .accessibilityLabel("Take the \(pose.rawValue) photo")
                .disabled(camera.status != .ready || countdown != nil || working)
                Button { camera.flip() } label: {
                    Image(systemName: "arrow.triangle.2.circlepath.camera").font(Theme.font(20)).foregroundStyle(Theme.text)
                        .frame(width: 80, height: 44)
                }
                .accessibilityLabel("Switch camera")
                .disabled(countdown != nil)
            }
            .buttonStyle(.plain)
        }
    }

    private func wide(_ title: String, solid: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.font(16, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(Capsule().fill(solid ? Theme.accent : Theme.surfaceHigh))
                .foregroundStyle(solid ? Color.black : Theme.text)
        }
        .buttonStyle(.plain)
    }

    private func shoot() {
        failure = nil
        Task {
            if timer {
                for second in stride(from: Self.timerSeconds, to: 0, by: -1) {
                    countdown = second
                    try? await Task.sleep(for: .seconds(1))
                }
                countdown = nil
            }
            working = true
            defer { working = false }
            guard let photo = await camera.capture() else {
                failure = "The photo couldn't be taken. Try again."
                return
            }
            captured = photo
            preview = await Task.detached(priority: .userInitiated) { PhotoThumbnail.decode(photo, maxPixels: 1200) }.value
        }
    }

    /// Saves the checked photo and moves to the next pose not yet taken; after the last, closes.
    private func keep() {
        guard let captured else { return }
        working = true
        defer { working = false }
        guard data.addPhoto(captured, pose: pose, at: .now) else { return }
        taken.insert(pose)
        self.captured = nil
        preview = nil
        if let next = PhotoPose.allCases.first(where: { !taken.contains($0) }) {
            pose = next
        } else {
            onDone()
        }
    }
}
