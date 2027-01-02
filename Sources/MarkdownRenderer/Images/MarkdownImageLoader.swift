public import CoreGraphics
public import Foundation

/// Provides the images of a document.
///
/// Without a loader, views show the alternative text of an image. ``MarkdownRemoteImageLoader`` loads images from the internet
/// and from the text itself. Create your own loader for images that are part of the app or come from a service that needs more
/// than a URL.
///
/// Only a ``MarkdownRemoteImageLoader`` can create animated images. If your loader finds GIF files somewhere else, let it pass
/// them on to that one, and return the result unchanged:
///
/// ```swift
/// struct AppImageLoader: MarkdownImageLoader {
///     private let loader = {
///         var loader = MarkdownRemoteImageLoader()
///         loader.allowedSchemes = ["file"]
///         return loader
///     }()
///
///     func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
///         guard url.scheme == "app",
///               let file = Bundle.main.url(forResource: url.lastPathComponent, withExtension: nil)
///         else { throw .unsupportedURL }
///         return try await loader.image(for: file)
///     }
/// }
/// ```
///
/// If you only have the data of a file, pass it on as a `data` URL.
///
/// Images are kept and shared by all views whose loaders are equal. Structures get the `Hashable` conformance for free if all
/// their properties are hashable. Classes and actors are compared by their identity.
public protocol MarkdownImageLoader: Sendable, Hashable {
    /// Returns the image for a URL. Throwing an error shows the alternative text instead.
    ///
    /// The function can only throw a ``MarkdownImageError``. Wrap the errors of other functions in
    /// ``MarkdownImageError/loadingFailed(_:)``.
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
///
/// Later versions can add other reasons, so a `switch` over them needs an `@unknown default`.
#if hasAttribute(nonexhaustive)
@nonexhaustive
#endif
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

/// An image together with its scale. The images of a ``MarkdownRemoteImageLoader`` can also be animated.
public struct MarkdownLoadedImage: Sendable {
    // MARK: - Public Properties
    /// The pixels.
    ///
    /// For an animated image, a loader provides the first frame. In a ``MarkdownTextItem``, this is the frame that was visible.
    public let cgImage: CGImage

    /// The number of pixels per point.
    public let scale: CGFloat

    /// The other frames, if there are some.
    var animation: ImageAnimation?

    /// Whether the image moves.
    ///
    /// This is `false` for a file with several frames if only the first one was loaded, because the image is too large or
    /// ``MarkdownRemoteImageLoader/loadsAnimations`` is turned off.
    public var isAnimated: Bool { animation != nil }

    /// The size in points.
    public var size: CGSize {
        CGSize(width: CGFloat(cgImage.width) / scale, height: CGFloat(cgImage.height) / scale)
    }

    // MARK: - Initializers
    /// Creates an image without an animation.
    ///
    /// To show all frames of a GIF file, let a ``MarkdownRemoteImageLoader`` read it, and return its result unchanged.
    public init(cgImage: CGImage, scale: CGFloat = 1) {
        self.cgImage = cgImage
        self.scale = scale
    }
}
