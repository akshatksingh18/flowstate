import ImageIO
import SwiftUI

/// A progress photo filling its frame, decoded off the main thread at the size it is shown.
struct PhotoThumbnail: View {
    let photo: ProgressPhoto
    var maxPixels = 600

    @State private var image: CGImage?

    var body: some View {
        Rectangle()
            .fill(Theme.surfaceHigh)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 1).resizable().scaledToFill()
                } else {
                    Image(systemName: "person.fill").font(.system(size: 22)).foregroundStyle(Theme.text2)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .task(id: photo.id) {
                let data = photo.jpeg, size = maxPixels
                image = await Task.detached(priority: .userInitiated) { Self.decode(data, maxPixels: size) }.value
            }
            .accessibilityLabel("\(photo.pose.name) photo")
    }

    nonisolated static func decode(_ data: Data, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
