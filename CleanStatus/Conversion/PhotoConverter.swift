import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ConversionError: Error, Equatable {
    case unreadableImage
    case unreadableVideo
    case exportFailed(String)
}

enum PhotoConverter {
    /// Re-encodes a photo (JPEG, HEIC, PNG…) as an upright JPEG whose short edge is
    /// at most `preset.photoShortEdge`. Never upscales.
    static func convert(_ data: Data, preset: ConversionPreset, to directory: URL) throws -> URL {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0
        else { throw ConversionError.unreadableImage }

        let longEdge = Double(max(width, height))
        let shortEdge = Double(min(width, height))
        let scale = min(1, Double(preset.photoShortEdge) / shortEdge)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: Int((longEdge * scale).rounded()),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            throw ConversionError.unreadableImage
        }

        let url = directory.appendingPathComponent(UUID().uuidString).appendingPathExtension("jpg")
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw ConversionError.exportFailed("Could not create the photo file.")
        }
        // Convert to sRGB: if WhatsApp drops the Display P3 profile, food colours would look dull.
        let properties: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: preset.jpegQuality,
            kCGImageDestinationOptimizeColorForSharing: true,
        ]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw ConversionError.exportFailed("Could not save the photo.")
        }
        return url
    }
}
