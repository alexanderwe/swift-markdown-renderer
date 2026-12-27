public import CoreGraphics
public import Foundation

/// Provides the images of a document.
public protocol MarkdownImageLoader: Sendable {
    /// Returns the image for a URL. Throwing an error shows the alternative text instead.
    func image(for url: URL) async throws -> MarkdownLoadedImage
}

public struct MarkdownLoadedImage: Sendable {
    public let cgImage: CGImage

    /// The number of pixels per point.
    public let scale: CGFloat

    /// The size in points.
    public var size: CGSize {
        CGSize(width: CGFloat(cgImage.width) / scale, height: CGFloat(cgImage.height) / scale)
    }

    public init(cgImage: CGImage, scale: CGFloat = 1) {
        self.cgImage = cgImage
        self.scale = scale
    }
}
