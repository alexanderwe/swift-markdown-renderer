#if !os(watchOS)
public import CoreGraphics
public import Foundation
public import MarkdownCore

/// Receives events of a ``MarkdownTextView``.
@MainActor
public protocol MarkdownTextViewDelegate: AnyObject {
    /// Asks whether the system should open a link. Return `false` to handle or to ignore the link.
    ///
    /// Without an implementation, all links are opened. Documents from untrusted sources can contain links to any app.
    func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool

    /// Called after the user or the app changed ``MarkdownTextView/selectedRange``.
    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView)
}

extension MarkdownTextViewDelegate {
    public func markdownTextView(_: MarkdownTextView, shouldOpen _: URL) -> Bool { true }
    public func markdownTextViewDidChangeSelection(_: MarkdownTextView) {}
}

/// The properties that are the same on all platforms.
extension MarkdownTextView {
    /// The document to show. Use ``setDocument(_:animated:)`` for a message that is still being received.
    public var document: MarkdownDocument {
        get { controller.document }
        set { setDocument(newValue, animated: false) }
    }

    /// Replaces the document.
    ///
    /// - Parameter animated: Whether text that was not part of the previous document appears with the
    ///   ``streamingAnimation``.
    public func setDocument(_ document: MarkdownDocument, animated: Bool) {
        controller.show(document, isAnimated: animated)
        documentOrStyleDidChange()
    }

    /// The colors, fonts and distances.
    public var theme: MarkdownTheme {
        get { controller.style.theme }
        set { updateStyle { $0.theme = newValue } }
    }

    public var tableStyle: any MarkdownTableStyle {
        get { controller.style.tableStyle }
        set { updateStyle { $0.tableStyle = newValue } }
    }

    public var tableLayout: MarkdownTableLayout {
        get { controller.style.tableLayout }
        set { updateStyle { $0.tableLayout = newValue } }
    }

    /// The additional space between two lines.
    public var lineSpacing: CGFloat {
        get { controller.style.lineSpacing }
        set { updateStyle { $0.lineSpacing = newValue } }
    }

    /// How new text appears if the document is replaced with an animation.
    public var streamingAnimation: any MarkdownStreamingAnimation {
        get { controller.streamingAnimation }
        set { controller.streamingAnimation = newValue }
    }

    func updateStyle(_ change: (inout RenderStyle) -> Void) {
        var style = controller.style
        change(&style)
        guard style != controller.style else { return }
        controller.style = style
        documentOrStyleDidChange()
    }
}
#endif
