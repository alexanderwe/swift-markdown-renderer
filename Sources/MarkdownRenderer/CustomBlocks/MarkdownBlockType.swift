public import MarkdownRendererCore

/// The blocks that an app can show with a view of its own.
///
/// `Content` is what the view gets, for example a ``MarkdownRendererCore/MarkdownTable`` for ``table``:
///
/// ```swift
/// MarkdownView(text)
///     .markdownBlockView(for: .codeBlock(language: "mermaid")) { block in
///         DiagramView(source: block.content.code)
///     }
///     .markdownBlockView(for: .table) { block in
///         SortableTable(block.content)
///     }
/// ```
public struct MarkdownBlockType<Content: Sendable & Hashable>: Sendable {
    let kind: CustomBlockKind
    /// Extracts the content from the segments of a block.
    let content: @Sendable (ArraySlice<MarkdownSegment>) -> Content?
}

extension MarkdownBlockType where Content == MarkdownCodeBlock {
    // MARK: - Public Properties
    /// All code blocks, except for those in a language with a view of its own.
    public static var codeBlock: Self { codeBlock(.codeBlock(language: nil)) }

    // MARK: - Methods
    /// The code blocks in the language that is named after the opening fence. Upper and lower case make no difference.
    public static func codeBlock(language: String) -> Self {
        codeBlock(.codeBlock(language: language.lowercased()))
    }

    private static func codeBlock(_ kind: CustomBlockKind) -> Self {
        Self(kind: kind) { segments in
            let chunks = segments.compactMap { if case let .code(chunk) = $0.content { chunk } else { nil } }
            return MarkdownCodeBlock(language: chunks.first?.language, code: chunks.map(\.code).joined(separator: "\n"))
        }
    }
}

extension MarkdownBlockType where Content == MarkdownTable {
    /// All tables, however many rows they have.
    public static var table: Self {
        Self(kind: .table) { segments in
            let chunks = segments.compactMap { if case let .table(chunk) = $0.content { chunk } else { nil } }
            let rows = chunks.flatMap(\.rows)
            guard let alignments = chunks.first?.alignments, let header = rows.first else { return nil }
            return MarkdownTable(alignments: alignments, header: header, rows: Array(rows.dropFirst()))
        }
    }
}

extension MarkdownBlockType where Content == MarkdownImage {
    /// The images on a line of their own. Images that are links or next to other images are not included.
    ///
    /// To add a context menu or an action to all images, see ``MarkdownItemType/image``.
    public static var image: Self {
        Self(kind: .image) { $0.first?.content.image }
    }
}

extension MarkdownBlockType where Content == String {
    /// The formulas on a line of their own. The content is the LaTeX source.
    public static var math: Self {
        Self(kind: .math) { segments in
            if case let .math(latex) = segments.first?.content { latex } else { nil }
        }
    }
}

extension MarkdownBlockType where Content == String {
    // MARK: - Public Properties
    /// All HTML on lines of its own, except for elements with a view of their own. The content is the HTML source.
    ///
    /// Without a view, HTML is shown as text. HTML next to text is not included, such as `<kbd>` in a sentence. Neither are
    /// lines with nothing but `<br>`, which are empty lines.
    ///
    /// An empty line ends most blocks of HTML. An element with empty lines consists of several blocks, and the text between them
    /// is Markdown.
    ///
    /// - Important: HTML can contain scripts and load content from any server. Do not pass it to a web view unchecked if it
    ///   comes from other people or from a language model.
    public static var html: Self { html(.html(element: nil)) }

    // MARK: - Methods
    /// The HTML that begins with a certain element, such as `video`. Upper and lower case make no difference.
    ///
    /// All other HTML is still shown as text. See ``html`` for what is included.
    public static func html(element: String) -> Self {
        html(.html(element: element.lowercased()))
    }

    private static func html(_ kind: CustomBlockKind) -> Self {
        Self(kind: kind) { $0.first?.content.html(isGrowing: true) }
    }
}

/// A ``MarkdownBlockType`` without the type of its content.
enum CustomBlockKind: Sendable, Hashable {
    /// Without a language, it stands for all code blocks.
    case codeBlock(language: String?)
    case table
    case image
    case math
    /// Without an element, it stands for all HTML.
    case html(element: String?)
}

extension MarkdownSegment.Content {
    // MARK: - Private Properties
    /// The image if there is nothing else.
    fileprivate var image: MarkdownImage? {
        guard case let .paragraph(inlines) = self, inlines.count == 1, case let .image(image) = inlines[0] else { return nil }
        return image
    }

    // MARK: - Methods
    /// The kinds that include a block with this content, from the most specific to the most general one.
    ///
    /// - Parameter isGrowing: Whether more of this content can follow, because the text is still being received.
    func customBlockKinds(isGrowing: Bool) -> [CustomBlockKind] {
        if let html = html(isGrowing: isGrowing) {
            return [.html(element: html.htmlElement?.lowercased() ?? ""), .html(element: nil)]
        }
        return switch self {
        case let .code(chunk): [.codeBlock(language: chunk.language?.lowercased() ?? ""), .codeBlock(language: nil)]
        case .table: [.table]
        case .math: [.math]
        case .paragraph: image == nil ? [] : [.image]
        case .heading, .html, .thematicBreak: []
        }
    }

    /// The source if there is nothing but HTML.
    ///
    /// In Markdown, `<video>` begins a block of HTML. With `</video>` in the same line, it is a paragraph with two tags instead.
    /// Apps should not have to know about that.
    ///
    /// - Parameter isGrowing: Whether the last tag can be incomplete. A view would otherwise disappear while it is received.
    func html(isGrowing: Bool) -> String? {
        if case let .html(html) = self { return html }
        guard case let .paragraph(inlines) = self, case .html = inlines.first else { return nil }
        var result = ""
        for (index, inline) in inlines.enumerated() {
            switch inline {
            case let .html(html): result += html
            case .softBreak, .lineBreak: result += "\n"
            case let .text(text):
                let visible = text.drop(while: \.isWhitespace)
                guard visible.isEmpty || isGrowing && index == inlines.count - 1 && visible.hasPrefix("<") else { return nil }
                result += text
            default: return nil
            }
        }
        return result
    }
}

extension String {
    /// The name of the first element, or `nil` for a comment or a closing tag.
    fileprivate var htmlElement: Substring? {
        let source = drop(while: \.isWhitespace)
        guard source.hasPrefix("<") else { return nil }
        let name = source.dropFirst().prefix { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
        return name.isEmpty ? nil : name
    }
}
