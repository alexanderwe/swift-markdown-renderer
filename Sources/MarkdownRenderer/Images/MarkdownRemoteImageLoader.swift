public import CoreGraphics
public import Foundation
import os

/// Downloads images and prepares them for the screen.
///
/// Views show no images until you choose a loader. In SwiftUI, there are two shorthands for this one:
///
/// ```swift
/// MarkdownView(text).markdownImageLoader(.embedded)  // Only images that are a part of the text
/// MarkdownView(text).markdownImageLoader(.remote)    // Images from the internet as well
/// ```
///
/// The loader is careful, because you may not have checked where the text comes from: it only uses secure connections, even
/// after a redirect, sends no cookies, stops at a certain number of bytes and refuses images that would need too much memory.
/// Large images are scaled down while they are decoded.
///
/// Animated images such as GIF files play while they are visible, unless the user has turned that off in the accessibility
/// settings of the system. Set ``loadsAnimations`` to `false` to only show their first frame.
///
/// ```swift
/// var loader = MarkdownRemoteImageLoader()
/// loader.maximumByteCount = 2_000_000
///
/// MarkdownView(text)
///     .markdownImageLoader(loader)
/// ```
///
/// The URL of an image can still leak data, for example if a language model is tricked into writing a part of the conversation
/// into it. Wrap the loader to only accept servers you trust:
///
/// ```swift
/// struct TrustedImageLoader: MarkdownImageLoader {
///     private let loader = MarkdownRemoteImageLoader()
///
///     func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
///         guard url.host() == "images.example.com" else { throw .unsupportedURL }
///         return try await loader.image(for: url)
///     }
/// }
/// ```
public struct MarkdownRemoteImageLoader: MarkdownImageLoader {
    /// Compares sessions of any type.
    private struct Session: Sendable, Hashable {
        // MARK: - Public Properties
        let value: any MarkdownImageSession

        // MARK: - Methods
        static func == (lhs: Self, rhs: Self) -> Bool {
            AnyHashable(lhs.value) == AnyHashable(rhs.value)
        }

        func hash(into hasher: inout Hasher) {
            hasher.combine(AnyHashable(value))
        }
    }

    // MARK: - Public Properties
    /// The kinds of URLs to load, in lowercase letters.
    ///
    /// By default, these are `https` and `data`. A `data` URL contains the image itself, so loading it reveals nothing. Add
    /// `http` only for servers you know, because anyone in the same network can see and replace such images. Add `file` only if
    /// you trust the text.
    public var allowedSchemes: Set = ["https", "data"]

    /// The size of the largest file to download.
    public var maximumByteCount = 20_000_000

    /// The number of pixels of the largest image to decode.
    ///
    /// A file of a few kilobytes can contain an image that needs gigabytes of memory.
    public var maximumPixelCount = 50_000_000

    /// The longest side in pixels an image has in memory. Larger ones are scaled down, but keep their size in the text.
    public var maximumPixelLength = {
        #if os(watchOS)
        1024
        #else
        2048
        #endif
    }()

    /// Whether animated images play. GIF, PNG, WebP, HEIC and AVIF files can contain several frames.
    ///
    /// Images that are larger than ``maximumPixelLength`` always show their first frame. Playing them needs a lot of energy.
    public var loadsAnimations = true

    /// The number of pixels per point of images whose name does not contain it, such as `photo@2x.png`.
    public var scale: CGFloat = 1

    // MARK: - Private Properties
    /// `nil` creates the standard session when the first image is loaded, and not already when a view is created.
    private let session: Session?

    /// The addresses that no server is needed for. Sessions of an app may only know servers.
    private static let localSchemes: Set = ["data", "file"]

    // MARK: - Initializers
    /// Creates a loader with a session that keeps images on disk, and gives up after 60 seconds.
    public init() {
        session = nil
    }

    /// Creates a loader with your own session, which can be a `URLSession` or a type of your app.
    ///
    /// The session determines the timeouts and the cache. By default, a server that keeps sending data to a `URLSession` can take
    /// seven days, so set `timeoutIntervalForResource` in its configuration.
    ///
    /// Addresses with the schemes `data` and `file` need no server, so the session is not asked for them.
    public init(session: any MarkdownImageSession) {
        self.session = Session(value: session)
    }

    // MARK: - Methods
    public func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard let scheme = url.scheme?.lowercased(), allowedSchemes.contains(scheme) else {
            Logger.images.error("""
            Addresses with the scheme "\(url.scheme ?? "", privacy: .public)" are not allowed. \
            \(url.logDescription, privacy: .private)
            """)
            throw .unsupportedURL
        }
        let isLocal = Self.localSchemes.contains(scheme)
        let limit = isLocal ? ImageLoadingLimit.local : .remote
        guard await limit.begin() else { throw .cancelled }
        defer { limit.end() }
        let session = isLocal ? nil : session?.value
        return try await ImageDecoder.shared.decode(
            data(from: url, session: session ?? URLSession.markdownImages),
            from: url,
            scale: url.imageScale ?? scale,
            maximumPixelCount: maximumPixelCount,
            maximumPixelLength: maximumPixelLength,
            includesAnimation: loadsAnimations,
        )
    }

    private func data(from url: URL, session: any MarkdownImageSession) async throws(MarkdownImageError) -> Data {
        let request = MarkdownImageRequest(url: url, maximumByteCount: maximumByteCount, allowedSchemes: allowedSchemes)
        let data: Data
        do {
            data = try await session.data(for: request)
        } catch {
            // Most sessions report that like any other error, and then a view would not ask for the image again.
            throw Task.isCancelled ? .cancelled : error
        }
        guard data.count <= maximumByteCount else { throw .loadingFailed(URLError(.dataLengthExceedsMaximum)) }
        return data
    }

    /// Whether an address has one of the allowed schemes. Does not create a URL, because an address can contain a whole image.
    func allows(_ address: String) -> Bool {
        address.firstIndex(of: ":").map { allowedSchemes.contains(address[..<$0].lowercased()) } ?? false
    }
}

extension MarkdownImageLoader where Self == MarkdownRemoteImageLoader {
    /// Shows images from the internet and those that are a part of the text.
    ///
    /// The text decides which servers receive a request, see ``MarkdownRemoteImageLoader`` for how to restrict them.
    public static var remote: Self { Self() }

    /// Only shows images that are a part of the text, as a `data` URL. No server ever finds out that somebody reads it.
    ///
    /// This is a ``MarkdownRemoteImageLoader`` too, but one that never downloads anything. That way, embedded images have the
    /// same limits and can be animated as well.
    public static var embedded: Self {
        var loader = Self()
        loader.allowedSchemes = ["data"]
        return loader
    }
}

extension URLSession {
    fileprivate static let markdownImages: URLSession = {
        // Without cookies and credentials, servers cannot recognize the user.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.timeoutIntervalForRequest = 20
        configuration.timeoutIntervalForResource = 60
        // Apps without a sandbox share the directory for caches.
        let name = Bundle.main.bundleIdentifier ?? ProcessInfo.processInfo.processName
        configuration.urlCache = URLCache(
            memoryCapacity: 4_000_000,
            // Files of more than 5 % of this size are not kept.
            diskCapacity: 200_000_000,
            directory: .cachesDirectory.appending(components: name, "MarkdownImages"),
        )
        return URLSession(configuration: configuration)
    }()
}

extension URL {
    /// The scale from a name like `photo@2x.png`.
    fileprivate var imageScale: CGFloat? {
        guard scheme != "data" else { return nil }
        let name = deletingPathExtension().lastPathComponent
        return [2, 3].first { name.hasSuffix("@\(Int($0))x") }
    }
}
