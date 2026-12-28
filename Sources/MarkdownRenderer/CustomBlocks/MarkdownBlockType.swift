public import MarkdownCore

/// The blocks that an app can show with a view of its own.
///
/// `Content` is what the view gets, for example a ``MarkdownTable`` for ``table``:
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
    /// All code blocks, except for those in a language with a view of its own.
    public static var codeBlock: Self { codeBlock(.codeBlock(language: nil)) }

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

/// A ``MarkdownBlockType`` without the type of its content.
enum CustomBlockKind: Sendable, Hashable {
    /// Without a language, it stands for all code blocks.
    case codeBlock(language: String?)
    case table
    case image
    case math
}

extension MarkdownSegment.Content {
    /// The kinds that include a block with this content, from the most specific to the most general one.
    var customBlockKinds: [CustomBlockKind] {
        switch self {
        case let .code(chunk): [.codeBlock(language: chunk.language?.lowercased() ?? ""), .codeBlock(language: nil)]
        case .table: [.table]
        case .math: [.math]
        case .paragraph: image == nil ? [] : [.image]
        case .heading, .html, .thematicBreak: []
        }
    }

    /// The image if there is nothing else.
    fileprivate var image: MarkdownImage? {
        guard case let .paragraph(inlines) = self, inlines.count == 1, case let .image(image) = inlines[0] else { return nil }
        return image
    }
}
