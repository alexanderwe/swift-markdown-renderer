/// A parsed Markdown document.
///
/// A document is an immutable value that can be created on any thread and shared freely.
/// Parsing large sources off the main actor keeps scrolling smooth:
///
/// ```swift
/// let document = await MarkdownDocument.parse(source)
/// ```
public struct MarkdownDocument: Sendable, Hashable {
    // MARK: - Public Properties
    /// The Markdown source this document was parsed from.
    public let source: String

    /// The top-level blocks in source order, followed by the footnote definitions.
    public let blocks: [MarkdownBlock]

    /// The rendered text, without any Markdown syntax.
    ///
    /// Selection ranges refer to this string and count UTF-16 code units, like `NSString`.
    /// Images and formulas are represented by a single object replacement character (`U+FFFC`).
    public let text: String

    /// The blocks flattened into the units that are laid out one by one.
    package let segments: [MarkdownSegment]

    /// The options the source was parsed with, which are needed to relate the text to the source.
    let options: MarkdownParsingOptions

    /// Whether more text is expected, so that the last block can still change.
    package internal(set) var isProvisional = false

    // MARK: - Initializers
    /// Creates a document from already parsed blocks.
    package init(source: String, blocks: [MarkdownBlock]) {
        var builder = SegmentBuilder()
        builder.append(blocks)
        self.init(source: source, options: MarkdownParsingOptions(), blocks: blocks, flattened: builder)
    }

    init(source: String, options: MarkdownParsingOptions, blocks: [MarkdownBlock], flattened: SegmentBuilder) {
        self.source = source
        self.options = options
        self.blocks = blocks
        self.segments = flattened.segments
        self.text = flattened.text
    }

    /// Parses a Markdown source on the current thread.
    public init(parsing source: String, options: MarkdownParsingOptions = MarkdownParsingOptions()) {
        self = FinishedPart().document(
            source: source,
            options: options,
            appending: BlockParser.parseDocument(source, options: options),
        )
    }

    // MARK: - Methods
    /// Parses a Markdown source without blocking the calling actor.
    @concurrent
    public static func parse(
        _ source: String,
        options: MarkdownParsingOptions = MarkdownParsingOptions(),
    ) async -> MarkdownDocument {
        MarkdownDocument(parsing: source, options: options)
    }

    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.source == rhs.source && lhs.blocks == rhs.blocks && lhs.isProvisional == rhs.isProvisional
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(source)
    }
}

/// The syntax extensions that are recognized while parsing.
public struct MarkdownParsingOptions: Sendable, Hashable {
    // MARK: - Public Properties
    /// Recognizes `$…$`, `$$…$$`, `\(…\)` and `\[…\]` as formulas.
    public var parsesMath: Bool

    /// Recognizes `[^label]` footnotes.
    public var parsesFootnotes: Bool

    /// Recognizes the HTML tags within text that only format it.
    ///
    /// - `<br>` starts a new line, which is the only way to do so in a table cell.
    /// - `<sub>` and `<sup>` create subscripts and superscripts, `<u>` and `<ins>` underline text, and `<kbd>` shows a key in the
    ///   style of inline code. Markdown has no equivalent for them.
    /// - `<b>`, `<strong>`, `<i>`, `<em>`, `<s>`, `<strike>` and `<del>` are the same as emphasis and strikethrough.
    ///
    /// Attributes are ignored. All other tags, and those that are never closed, are shown as text.
    public var parsesInlineHTML: Bool

    // MARK: - Initializers
    public init(parsesMath: Bool = true, parsesFootnotes: Bool = true, parsesInlineHTML: Bool = true) {
        self.parsesMath = parsesMath
        self.parsesFootnotes = parsesFootnotes
        self.parsesInlineHTML = parsesInlineHTML
    }
}
