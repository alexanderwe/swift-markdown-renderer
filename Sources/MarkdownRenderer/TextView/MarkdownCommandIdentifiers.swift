#if canImport(UIKit) && !os(watchOS)
public import UIKit

/// The commands that ``MarkdownTextViewDelegate`` suggests for a link. Their titles are translated, so look for the identifiers
/// to leave out one of them or to insert your own next to it.
extension UIAction.Identifier {
    /// Opens a link, if ``MarkdownTextViewDelegate/markdownTextView(_:shouldOpen:)`` allows it.
    public static let markdownOpenLink = Self("markdown-renderer.open-link")
    /// Copies the address of a link.
    public static let markdownCopyLink = Self("markdown-renderer.copy-link")
    /// Shares the address of a link.
    public static let markdownShareLink = Self("markdown-renderer.share-link")
}
#elseif canImport(AppKit)
public import AppKit

/// The commands that ``MarkdownTextViewDelegate`` suggests for a link. Their titles are translated, so look for the identifiers
/// to leave out one of them or to insert your own next to it.
extension NSUserInterfaceItemIdentifier {
    /// Opens a link, if ``MarkdownTextViewDelegate/markdownTextView(_:shouldOpen:)`` allows it.
    public static let markdownOpenLink = Self("markdown-renderer.open-link")
    /// Copies the address of a link.
    public static let markdownCopyLink = Self("markdown-renderer.copy-link")
    /// Shares the address of a link.
    public static let markdownShareLink = Self("markdown-renderer.share-link")
}
#endif
