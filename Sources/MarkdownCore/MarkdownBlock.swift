/// A structural element of a Markdown document, such as a paragraph or a table.
public struct MarkdownBlock: Sendable, Hashable, Identifiable {
    /// Identifies a block by its position in the document tree.
    ///
    /// Blocks keep their identity while text is appended to the document.
    public struct ID: Sendable, Hashable {
        package let path: [Int]

        package init(path: [Int]) {
            self.path = path
        }

        package func appending(_ index: Int) -> ID {
            ID(path: path + [index])
        }
    }

    public let id: ID
    public let kind: Kind

    /// The UTF-8 offsets this block covers in ``MarkdownDocument/source``.
    public let sourceRange: Range<Int>

    package init(id: ID, kind: Kind, sourceRange: Range<Int>) {
        self.id = id
        self.kind = kind
        self.sourceRange = sourceRange
    }
}

extension MarkdownBlock {
    /// The type of a block together with its content.
    public indirect enum Kind: Sendable, Hashable {
        case paragraph([MarkdownInline])
        case heading(level: Int, [MarkdownInline])
        case blockQuote([MarkdownBlock])
        case list(MarkdownList)
        case codeBlock(MarkdownCodeBlock)
        case table(MarkdownTable)
        /// A formula that stands on its own line. The associated value is the LaTeX source.
        case math(String)
        /// Raw HTML, which is shown as text.
        case html(String)
        case thematicBreak
        case footnote(MarkdownFootnote)
    }
}

/// An ordered, unordered or task list.
public struct MarkdownList: Sendable, Hashable {
    public struct Item: Sendable, Hashable {
        /// The state of the checkbox, or `nil` if this is not a task list item.
        public let checkbox: Checkbox?
        public let blocks: [MarkdownBlock]

        package init(checkbox: Checkbox?, blocks: [MarkdownBlock]) {
            self.checkbox = checkbox
            self.blocks = blocks
        }
    }

    public enum Checkbox: Sendable, Hashable {
        case checked
        case unchecked
    }

    /// The number of the first item, or `nil` for an unordered list.
    public let start: Int?

    /// Whether the items are separated by blank lines in the source.
    public let isLoose: Bool
    public let items: [Item]

    package init(start: Int?, isLoose: Bool, items: [Item]) {
        self.start = start
        self.isLoose = isLoose
        self.items = items
    }
}

/// A fenced or indented block of code.
public struct MarkdownCodeBlock: Sendable, Hashable {
    /// The language named after the opening fence, for example `swift`.
    public let language: String?

    /// The code without a trailing newline.
    public let code: String

    package init(language: String?, code: String) {
        self.language = language
        self.code = code
    }
}

/// A table with one header row.
public struct MarkdownTable: Sendable, Hashable {
    public enum Alignment: Sendable, Hashable {
        case leading
        case center
        case trailing
    }

    /// The alignment of every column, or `nil` where the source does not specify one.
    public let alignments: [Alignment?]
    public let header: [[MarkdownInline]]

    /// The body rows. Every row has as many cells as ``alignments``.
    public let rows: [[[MarkdownInline]]]

    package init(alignments: [Alignment?], header: [[MarkdownInline]], rows: [[[MarkdownInline]]]) {
        self.alignments = alignments
        self.header = header
        self.rows = rows
    }
}

/// The content a footnote reference points to.
public struct MarkdownFootnote: Sendable, Hashable {
    /// The position in the list of footnotes, starting at 1.
    public let number: Int
    public let label: String
    public let blocks: [MarkdownBlock]

    package init(number: Int, label: String, blocks: [MarkdownBlock]) {
        self.number = number
        self.label = label
        self.blocks = blocks
    }
}

/// A piece of text inside a block.
public indirect enum MarkdownInline: Sendable, Hashable {
    case text(String)
    case code(String)
    case emphasis([MarkdownInline])
    case strong([MarkdownInline])
    case strikethrough([MarkdownInline])
    case link(MarkdownLink)
    case image(MarkdownImage)
    /// A formula within a line of text. The associated value is the LaTeX source.
    case math(String)
    /// A formula written with the delimiters `$$…$$` or `\[…\]`. The associated value is the LaTeX source.
    ///
    /// It is shown separately from the text if it stands on its own line, and like ``math(_:)`` otherwise.
    case displayMath(String)
    /// Raw HTML, which is shown as text.
    case html(String)
    case footnoteReference(number: Int, label: String)
    /// A line ending in the source that is rendered as a space.
    case softBreak
    case lineBreak
}

public struct MarkdownLink: Sendable, Hashable {
    public let destination: String
    public let title: String?
    public let content: [MarkdownInline]

    package init(destination: String, title: String?, content: [MarkdownInline]) {
        self.destination = destination
        self.title = title
        self.content = content
    }
}

public struct MarkdownImage: Sendable, Hashable {
    public let source: String
    public let title: String?

    /// The description of the image, used by assistive technologies and while loading.
    public let alternativeText: String

    package init(source: String, title: String?, alternativeText: String) {
        self.source = source
        self.title = title
        self.alternativeText = alternativeText
    }
}
