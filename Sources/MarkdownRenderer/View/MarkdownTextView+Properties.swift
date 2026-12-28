#if !os(watchOS)
public import CoreGraphics
public import Foundation
public import MarkdownCore

/// Receives events of a ``MarkdownTextView``.
@MainActor
public protocol MarkdownTextViewDelegate: AnyObject {
    /// Asks whether the system should open a link. Return `false` to handle or to ignore the link.
    ///
    /// Without an implementation, all links are opened except those to files, which could start any app on a Mac. Documents
    /// from untrusted sources can still contain links to any app that has registered a URL scheme.
    func markdownTextView(_ textView: MarkdownTextView, shouldOpen url: URL) -> Bool

    /// Called after the user or the app changed ``MarkdownTextView/selectedRange``.
    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView)
}

extension MarkdownTextViewDelegate {
    public func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool { url.isOpenedByDefault }
    public func markdownTextViewDidChangeSelection(_: MarkdownTextView) {}
}

extension URL {
    /// Whether the system opens a link if the app does not decide about it.
    ///
    /// A click on a link to a file starts an app or connects to a file server, and its text can claim to be something else.
    var isOpenedByDefault: Bool { !isFileURL }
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
    /// - Parameters:
    ///   - document: The new document. Layouts of the parts that did not change are used again.
    ///   - animated: Whether text that was not part of the previous document appears with the ``streamingAnimation``.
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

    public var codeBlockStyle: any MarkdownCodeBlockStyle {
        get { controller.style.codeBlockStyle }
        set { updateStyle { $0.codeBlockStyle = newValue } }
    }

    /// The additional space between two lines.
    public var lineSpacing: CGFloat {
        get { controller.style.lineSpacing }
        set { updateStyle { $0.lineSpacing = newValue } }
    }

    /// Provides the images, or `nil` to show the alternative text instead.
    ///
    /// The standard value is a ``MarkdownRemoteImageLoader``, which downloads images through secure connections. Turn images
    /// off for text you do not trust, such as the output of a language model. An image can otherwise send data from the
    /// conversation to a server as part of its URL.
    public var imageLoader: (any MarkdownImageLoader)? {
        get { controller.imageLoader }
        set {
            guard newValue.map({ AnyHashable($0) }) != imageLoader.map({ AnyHashable($0) }) else { return }
            controller.imageLoader = newValue
            documentOrStyleDidChange()
        }
    }

    /// Draws the formulas, or `nil` to show the LaTeX source instead.
    ///
    /// By default, this is a `SwiftMathRenderer` if the package trait `Math` is turned on, and `nil` otherwise.
    public var mathRenderer: (any MarkdownMathRenderer)? {
        get { controller.mathRenderer }
        set {
            guard newValue.map({ AnyHashable($0) }) != mathRenderer.map({ AnyHashable($0) }) else { return }
            controller.mathRenderer = newValue
            documentOrStyleDidChange()
        }
    }

    /// How new text appears if the document is replaced with an animation.
    public var streamingAnimation: any MarkdownStreamingAnimation {
        get { controller.streamingAnimation }
        set { controller.streamingAnimation = newValue }
    }

    /// The parts of the text with a background of their own, such as the matches of a search.
    ///
    /// If they overlap, the later ones are above the earlier ones. The highlights stay when the document changes, so that they
    /// remain while text arrives at its end. Remove or replace them together with a different document.
    public var highlights: [MarkdownHighlight] {
        get { controller.highlights }
        set {
            guard !newValue.isEmpty || !controller.highlights.isEmpty else { return }
            controller.highlights = newValue
            highlightsDidChange()
        }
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
