public import MarkdownRendererCore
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
/// If you receive single pieces and not the whole text, append them to a ``MarkdownStream``.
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
/// ### Showing images
///
/// You see the alternative text of an image until you choose where images may come from, see
/// ``SwiftUICore/View/markdownImageLoader(_:)-(MarkdownImageLoader)``.
///
/// ### Opening links
///
/// Links do nothing until you allow them with ``SwiftUICore/View/markdownAllowsOpeningLinks(where:)``. They then open with the
/// `openURL` action of the environment. Replace it to ask for confirmation first or to handle links in your app, which is
/// recommended for text you do not trust.
public struct MarkdownView: View {
    private enum Content {
        case source(String, isComplete: Bool)
        case document(MarkdownDocument)
        case stream(MarkdownStream)
    }

    // MARK: - Private Properties
    private let content: Content

    // MARK: - Initializers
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
        content = .document(document)
    }

    /// Creates a view that follows a stream. New text appears with the streaming animation.
    public init(_ stream: MarkdownStream) {
        content = .stream(stream)
    }

    // MARK: - Subviews
    public var body: some View {
        // With a container, SwiftUI knows that this is always a single view. Without it, a `ForEach` in a lazy stack creates all
        // of its rows to count their views, which makes a long chat several times slower.
        ZStack {
            switch content {
            case let .source(source, isComplete):
                SourceView(source: source, isComplete: isComplete)
            case let .document(document):
                DocumentView(document: document, animatesChanges: false)
            case let .stream(stream):
                StreamView(stream: stream)
                    // The text of another stream is not new.
                    .id(ObjectIdentifier(stream))
            }
        }
    }
}

/// Shows a stream. It is a view of its own, so that new text only updates this view.
private struct StreamView: View {
    // MARK: - Public Properties
    let stream: MarkdownStream

    // MARK: - Subviews
    var body: some View {
        DocumentView(document: stream.document, animatesChanges: true)
    }
}

/// Shows a source. It is a view of its own, so that views with a document need neither a parser nor its options.
private struct SourceView: View {
    // MARK: - Environment Properties
    @Environment(\.markdownParsingOptions) private var parsingOptions

    // MARK: - State Properties
    @State private var parser = SourceParser()

    // MARK: - Public Properties
    let source: String
    let isComplete: Bool

    // MARK: - Subviews
    var body: some View {
        let input = SourceParser.Input(source: source, isComplete: isComplete, options: parsingOptions)
        let output = parser.output(for: input)
        DocumentView(document: output.document, animatesChanges: output.isContinuation)
    }
}
