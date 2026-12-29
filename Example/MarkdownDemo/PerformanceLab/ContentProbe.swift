@_spi(Diagnostics) import MarkdownRenderer

/// Knows whether the visible part of a document has been laid out.
///
/// A long document first shows an empty view and is parsed in the background. Without this signal, the lab would measure how
/// fast that empty view appears.
final class ContentProbe: MarkdownContentObserver {
    // MARK: - Public Properties
    private(set) var hasContent = false

    // MARK: - Methods
    func markdownViewDidShowContent() {
        hasContent = true
    }

    func reset() {
        hasContent = false
    }
}
