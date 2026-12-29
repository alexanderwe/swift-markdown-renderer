import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Decodes images one after the other, because a single one can need 200 MB of memory for a moment.
actor ImageDecoder {
    // MARK: - Public Properties
    static let shared = ImageDecoder()

    // MARK: - Private Properties
    /// The formats that are in use on websites.
    ///
    /// The system knows about 60 more, such as raw images of many cameras. Leaving them out means less code that has to deal
    /// with data from unknown sources.
    private static let types = Set([UTType.jpeg, .png, .gif, .webP, .heic, .heif, .tiff, .bmp, .ico].map(\.identifier))
        .union(["public.heics", "public.avif", "public.avis", "public.jpeg-xl"])

    // MARK: - Methods
    /// - Parameters:
    ///   - scale: The number of pixels per point.
    ///   - maximumPixelCount: The size of the largest image to decode.
    ///   - maximumPixelLength: The longest side of the result. A smaller image still has the original size in points.
    func decode(
        _ data: Data,
        scale: CGFloat,
        maximumPixelCount: Int,
        maximumPixelLength: Int,
    ) throws(MarkdownImageError) -> MarkdownLoadedImage {
        // Many images can be waiting that nobody needs anymore.
        guard !Task.isCancelled else { throw .cancelled }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let type = CGImageSourceGetType(source) as String?, Self.types.contains(type)
        else { throw .invalidData }

        let index = CGImageSourceGetPrimaryImageIndex(source)
        // Reading the properties does not decode the pixels yet.
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0,
              // The product of both could be too large for an integer.
              width <= maximumPixelCount / height
        else { throw .invalidData }

        let length = max(width, height)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Cameras do not turn the pixels, but only note how the camera was held.
            kCGImageSourceCreateThumbnailWithTransform: true,
            // Otherwise the image would be decoded on the main thread when it is drawn.
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: min(length, max(1, maximumPixelLength)),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else { throw .invalidData }
        let reduction = CGFloat(max(image.width, image.height)) / CGFloat(length)
        return MarkdownLoadedImage(cgImage: image, scale: scale * reduction)
    }
}
