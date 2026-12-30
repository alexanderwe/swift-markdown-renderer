import CoreGraphics
import Foundation
import ImageIO
import os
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
    ///   - url: Where the data comes from, for the log.
    ///   - scale: The number of pixels per point.
    ///   - maximumPixelCount: The size of the largest image to decode.
    ///   - maximumPixelLength: The longest side of the result. A smaller image still has the original size in points.
    ///   - includesAnimation: Whether the result can move.
    func decode(
        _ data: Data,
        from url: URL,
        scale: CGFloat,
        maximumPixelCount: Int,
        maximumPixelLength: Int,
        includesAnimation: Bool,
    ) throws(MarkdownImageError) -> MarkdownLoadedImage {
        // Many images can be waiting that nobody needs anymore.
        guard !Task.isCancelled else { throw .cancelled }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let type = CGImageSourceGetType(source) as String?, Self.types.contains(type)
        else { throw refusal(of: url, because: "The data is not an image in a supported format.") }
        // Other formats cannot be refined any number of times.
        guard type != UTType.jpeg.identifier || !JPEGScans.areExcessive(in: data) else {
            throw refusal(of: url, because: "Decoding the file would take too long.")
        }

        let index = CGImageSourceGetPrimaryImageIndex(source)
        // Reading the properties does not decode the pixels yet.
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0,
              // The product of both could be too large for an integer.
              width <= maximumPixelCount / height
        else { throw refusal(of: url, because: "The image is damaged or has more than \(maximumPixelCount) pixels.") }

        let length = max(width, height)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            // Cameras do not turn the pixels, but only note how the camera was held.
            kCGImageSourceCreateThumbnailWithTransform: true,
            // Otherwise the image would be decoded on the main thread when it is drawn.
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: min(length, max(1, maximumPixelLength)),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
            throw refusal(of: url, because: "The image is damaged.")
        }
        let reduction = CGFloat(max(image.width, image.height)) / CGFloat(length)
        var result = MarkdownLoadedImage(cgImage: image, scale: scale * reduction)
        // An image that has to be scaled down would keep a processor busy all the time if it moved.
        if includesAnimation, length <= maximumPixelLength {
            result.animation = ImageAnimation(source, pixelLength: length, byteCount: data.count)
        }
        return result
    }

    private func refusal(of url: URL, because reason: String) -> MarkdownImageError {
        Logger.images.error("\(reason, privacy: .public) \(url.logDescription, privacy: .private)")
        return .invalidData
    }

    /// Decodes a single frame.
    ///
    /// - Parameters:
    ///   - step: See ``ImageAnimation/duration(at:)``.
    ///   - size: The number of pixels on screen, or `nil` to keep the original size. Scaling takes much longer than decoding, and
    ///     would otherwise happen on the main thread when the frame is drawn.
    func frame(at step: Int, of animation: ImageAnimation, size: CGSize? = nil) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            // The limit was only checked for the first frame.
            kCGImageSourceThumbnailMaxPixelSize: animation.pixelLength,
        ]
        let index = step % animation.durations.count
        guard let image = CGImageSourceCreateThumbnailAtIndex(animation.source, index, options as CFDictionary)
        else { return nil }
        return size.flatMap(image.scaled) ?? image
    }
}

extension CGImage {
    /// Returns `nil` if there is nothing to scale, or no memory for it.
    fileprivate func scaled(to size: CGSize) -> CGImage? {
        guard size.width >= 1, size.height >= 1, size != CGSize(width: width, height: height),
              let space = colorSpace?.supportsOutput == true && colorSpace?.model == .rgb
              ? colorSpace : CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil,
                  width: Int(size.width),
                  height: Int(size.height),
                  bitsPerComponent: 8,
                  bytesPerRow: 0,
                  space: space,
                  // The pixel order of the screen, so that drawing the image needs no conversion.
                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue,
              )
        else { return nil }
        context.interpolationQuality = .high
        context.draw(self, in: CGRect(origin: .zero, size: size))
        return context.makeImage()
    }
}
