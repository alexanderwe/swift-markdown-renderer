public import MarkdownCore
public import SwiftUI

/// Shows Markdown with text that can be selected across all paragraphs, code blocks and tables.
///
/// ```swift
/// MarkdownView("**Hello**, _world_!")
/// ```
///
/// The view is as large as its content and never truncates or scrolls it. Put long documents into a `ScrollView`.
///
/// ### Showing text while it is received
///
/// Pass everything that was received so far, and whether that is all. The view continues where it stopped, closes markup that
/// is still open, and can animate the new text:
///
/// ```swift
/// MarkdownView(message.text, isComplete: message.isComplete)
///     .markdownStreamingAnimation(.fade)
/// ```
///
/// ### Changing the appearance
///
/// Modifiers for the font, the line spacing, the text alignment and the tint work as with a `Text`. They can be applied to a
/// whole screen, like ``SwiftUICore/View/markdownTheme(_:)`` and the other modifiers of this library.
///
/// Some modifiers have no effect, because only the views of SwiftUI itself can read them:
///
/// - Instead of `foregroundStyle(_:)`, use the colors of a ``MarkdownTheme``.
/// - Instead of `textSelection(_:)`, use ``SwiftUICore/View/markdownTextSelection(_:)``.
/// - Instead of `tint(_:)` on macOS, use ``MarkdownTheme/Text/linkColor``.
/// - `lineLimit(_:)` and `truncationMode(_:)` have no counterpart.
///
/// ### Opening links
///
/// Links are opened with the `openURL` action of the environment. Replace it to ask people first or to handle links in the
/// app, which is recommended for text from sources you do not trust.
public struct MarkdownView: View {
    private enum Content {
        case source(String, isComplete: Bool)
        case document(MarkdownDocument, animatesChanges: Bool)
    }

    private let content: Content

    /// Creates a view that parses a Markdown source.
    ///
    /// Long sources are parsed in the background. Their beginning is visible at once.
    ///
    /// - Parameters:
    ///   - source: The Markdown source. If it changes and still starts with the previous one, only the new text is parsed.
    ///   - isComplete: Whether no more text is expected. While it is `false`, markup that is still open, such as `**bold`,
    ///     is shown as if it were closed. The text does not jump when the rest arrives.
    public init(_ source: String, isComplete: Bool = true) {
        content = .source(source, isComplete: isComplete)
    }

    /// Creates a view for a document that is already parsed.
    ///
    /// This is the fastest way to show many messages, because scrolling does not have to parse anything.
    public init(_ document: MarkdownDocument) {
        self.init(document, animatesChanges: false)
    }

    /// Creates a view for a document that changes while it is visible.
    ///
    /// - Parameter animatesChanges: Whether text that was not part of the previous document appears with the streaming
    ///   animation. The first document never does.
    init(_ document: MarkdownDocument, animatesChanges: Bool) {
        content = .document(document, animatesChanges: animatesChanges)
    }

    public var body: some View {
        // With a container, SwiftUI knows that this is always a single view. Without it, a `ForEach` in a lazy stack creates all
        // of its rows to count their views, which makes a long chat several times slower.
        ZStack {
            switch content {
            case let .source(source, isComplete):
                SourceView(source: source, isComplete: isComplete)
            case let .document(document, animatesChanges):
                DocumentView(document: document, animatesChanges: animatesChanges)
            }
        }
    }
}

/// Shows a source. It is a view of its own, so that views with a document need neither a parser nor its options.
private struct SourceView: View {
    let source: String
    let isComplete: Bool

    @State private var parser = SourceParser()
    @Environment(\.markdownParsingOptions) private var parsingOptions

    var body: some View {
        let input = SourceParser.Input(source: source, isComplete: isComplete, options: parsingOptions)
        let output = parser.output(for: input)
        DocumentView(document: output.document, animatesChanges: output.isContinuation)
    }
}
