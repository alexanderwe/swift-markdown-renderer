public import SwiftUI

#if !os(watchOS)
/// Numbers for performance measurements. They are not part of the stable API.
@_spi(Diagnostics)
public enum MarkdownDiagnostics {
    public struct CacheStatistics: Sendable, Hashable {
        /// How often a paragraph, code block or table did not have to be laid out again.
        public let hits: Int
        public let misses: Int
    }

    /// Counts since the app was launched.
    public static var cacheStatistics: CacheStatistics {
        let statistics = LayoutCache.shared.statistics
        return CacheStatistics(hits: statistics.hits, misses: statistics.layouts)
    }
}
#endif

/// Finds out when a ``MarkdownView`` has something to show, which can be later than its first appearance.
@_spi(Diagnostics)
@MainActor
public protocol MarkdownContentObserver: AnyObject {
    /// Called whenever the visible part of a document is laid out. It reaches the screen with the current transaction.
    func markdownViewDidShowContent()
}

extension EnvironmentValues {
    @Entry var markdownContentObserver: (any MarkdownContentObserver)?
}

extension View {
    @_spi(Diagnostics)
    nonisolated public func markdownContentObserver(_ observer: (any MarkdownContentObserver)?) -> some View {
        environment(\.markdownContentObserver, observer)
    }
}
