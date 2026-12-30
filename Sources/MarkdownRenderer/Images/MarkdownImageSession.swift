public import Foundation

/// Downloads the files for a ``MarkdownRemoteImageLoader``.
///
/// `URLSession` is one. If your app has its own type for requests, conform it to this protocol to load images with it:
///
/// ```swift
/// extension APIClient: MarkdownImageSession {
///     func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data {
///         do {
///             return try await download(request.url)
///         } catch {
///             throw .loadingFailed(error)
///         }
///     }
/// }
///
/// MarkdownView(text)
///     .markdownImageLoader(MarkdownRemoteImageLoader(session: client))
/// ```
///
/// The loader still checks the address, the size and the contents of every file.
///
/// - Important: The text decides which servers receive a request. If you add a token or cookies, do it only for your own servers.
///
/// Images are kept and shared by all views whose loaders are equal, and equal loaders have equal sessions. Structures get the
/// `Hashable` conformance for free if all their properties are hashable, classes and actors are compared by their identity.
public protocol MarkdownImageSession: Sendable, Hashable {
    /// Returns the contents of a file.
    ///
    /// Throw an error if the server answers with a status code that stands for a failure. Otherwise the page with the error
    /// counts
    /// as a damaged image, and is not requested again.
    ///
    /// If the task is cancelled, the image is requested again when it is needed the next time, whatever error you throw.
    func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data
}

extension MarkdownImageSession where Self: AnyObject {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs === rhs
    }

    public nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// A file that a ``MarkdownRemoteImageLoader`` needs.
public struct MarkdownImageRequest: Sendable, Hashable {
    // MARK: - Public Properties
    /// The address, which has one of the ``MarkdownRemoteImageLoader/allowedSchemes``.
    public let url: URL

    /// The size of the largest file to download.
    ///
    /// The loader refuses larger ones. Stop the download at this size if you can, because they need memory until then.
    public let maximumByteCount: Int

    let allowedSchemes: Set<String>

    // MARK: - Methods
    /// Whether a server can redirect the request to another address.
    ///
    /// The loader does not see redirects. If you follow them, check every address with this method, and throw
    /// ``MarkdownImageError/unsupportedURL`` if it returns `false`.
    public func allowsRedirect(to url: URL) -> Bool {
        // A server must not decide to show a file of this device.
        guard let scheme = url.scheme?.lowercased() else { return false }
        return scheme.hasPrefix("http") && allowedSchemes.contains(scheme)
    }
}

extension URLSession: MarkdownImageSession {
    /// Stops as soon as it is clear that the file cannot be shown.
    public func data(for request: MarkdownImageRequest) async throws(MarkdownImageError) -> Data {
        try await ImageDownload(request: request).data(from: self)
    }
}
