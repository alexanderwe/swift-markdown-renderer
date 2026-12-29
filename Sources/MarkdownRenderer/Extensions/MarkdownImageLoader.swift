public import CoreGraphics
public import Foundation

/// Provides the images of a document.
///
/// ``MarkdownRemoteImageLoader`` is the standard loader. Create your own one for images that are part of the app or come from a
/// service that needs more than a URL.
///
/// Images are kept and shared by all views whose loaders are equal. Structures get the `Hashable` conformance for free if all
/// their properties are hashable, classes and actors are compared by their identity.
public protocol MarkdownImageLoader: Sendable, Hashable {
    /// Returns the image for a URL. Throwing an error shows the alternative text instead.
    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage
}

extension MarkdownImageLoader where Self: AnyObject {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs === rhs
    }

    public nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// The reasons why an image cannot be shown.
public enum MarkdownImageError: Error {
    /// The loader does not handle this kind of URL. It is not asked again.
    case unsupportedURL
    /// The data could not be retrieved. A view does not try it again, but the next one does.
    case loadingFailed(any Error)
    /// The data is not an image, or not one that can be shown. It is not requested again.
    case invalidData
    /// The image is no longer needed. It is requested again when it is needed the next time.
    case cancelled
}

public struct MarkdownLoadedImage: Sendable {
    // MARK: - Public Properties
    public let cgImage: CGImage

    /// The number of pixels per point.
    public let scale: CGFloat

    /// The size in points.
    public var size: CGSize {
        CGSize(width: CGFloat(cgImage.width) / scale, height: CGFloat(cgImage.height) / scale)
    }

    // MARK: - Initializers
    public init(cgImage: CGImage, scale: CGFloat = 1) {
        self.cgImage = cgImage
        self.scale = scale
    }
}
