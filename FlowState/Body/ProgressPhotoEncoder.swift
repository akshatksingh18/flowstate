import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Re-encodes a picked photo as a plain JPEG: upright, at most `maxPixels` on the long side,
/// with no EXIF, GPS, camera or date metadata, since ImageIO copies none into a new image.
enum ProgressPhotoEncoder {
    static let maxPixels = 2048
    static let quality = 0.8

    enum Failure: Error, Equatable {
        case unreadable
        case encodeFailed
    }

    static func encode(_ data: Data) throws -> Data {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw Failure.unreadable }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw Failure.encodeFailed
        }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: quality] as [CFString: Any] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure.encodeFailed }
        return output as Data
    }
}
