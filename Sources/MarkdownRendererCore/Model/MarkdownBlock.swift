public import Foundation

/// A structural element of a Markdown document, such as a paragraph or a table.
public struct MarkdownBlock: Sendable, Hashable, Identifiable {
    /// Identifies a block by its position in the document tree.
    ///
    /// Blocks keep their identity while text is appended to the document.
    public struct ID: Sendable, Hashable {
        // MARK: - Public Properties
        package let path: [Int]

        // MARK: - Initializers
        package init(path: [Int]) {
            self.path = path
        }

        // MARK: - Methods
        package func appending(_ index: Int) -> ID {
            ID(path: path + [index])
        }
    }

    // MARK: - Public Properties
    public let id: ID
    public let kind: Kind

    /// The UTF-8 offsets this block covers in ``MarkdownDocument/source``.
    public let sourceRange: Range<Int>

    // MARK: - Initializers
    package init(id: ID, kind: Kind, sourceRange: Range<Int>) {
        self.id = id
        self.kind = kind
        self.sourceRange = sourceRange
    }
}

extension MarkdownBlock {
    /// The type of a block together with its content.
    ///
    /// Later versions can add other types, so a `switch` over them needs an `@unknown default`.
    #if hasAttribute(nonexhaustive)
    @nonexhaustive
    #endif
    public indirect enum Kind: Sendable, Hashable {
        case paragraph([MarkdownInline])
        case heading(MarkdownHeading)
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

/// The title of a section.
public struct MarkdownHeading: Sendable, Hashable {
    // MARK: - Public Properties
    /// A number from 1 to 6. The most important heading has level 1.
    public let level: Int
    public let content: [MarkdownInline]

    // MARK: - Initializers
    package init(level: Int, content: [MarkdownInline]) {
        self.level = level
        self.content = content
    }
}

/// An ordered, unordered or task list.
public struct MarkdownList: Sendable, Hashable {
    /// An item of a list. It can contain several blocks, for example another list.
    public struct Item: Sendable, Hashable {
        // MARK: - Public Properties
        /// The state of the checkbox, or `nil` if this is not a task list item.
        public let checkbox: Checkbox?
        public let blocks: [MarkdownBlock]

        // MARK: - Initializers
        package init(checkbox: Checkbox?, blocks: [MarkdownBlock]) {
            self.checkbox = checkbox
            self.blocks = blocks
        }
    }

    /// The state of an item in a task list.
    public enum Checkbox: Sendable, Hashable {
        case checked
        case unchecked
    }

    // MARK: - Public Properties
    /// The number of the first item, or `nil` for an unordered list.
    public let start: Int?

    /// Whether there are blank lines between the items, or between the blocks of an item.
    public let isLoose: Bool
    public let items: [Item]

    // MARK: - Initializers
    package init(start: Int?, isLoose: Bool, items: [Item]) {
        self.start = start
        self.isLoose = isLoose
        self.items = items
    }
}

/// A fenced or indented block of code.
public struct MarkdownCodeBlock: Sendable, Hashable {
    // MARK: - Public Properties
    /// The language named after the opening fence, for example `swift`.
    public let language: String?

    /// The code without a trailing newline.
    public let code: String

    // MARK: - Initializers
    package init(language: String?, code: String) {
        self.language = language
        self.code = code
    }
}

/// A table with one header row.
public struct MarkdownTable: Sendable, Hashable {
    /// The side to which the text of a column is aligned.
    public enum Alignment: Sendable, Hashable {
        case leading
        case center
        case trailing
    }

    // MARK: - Public Properties
    /// The alignment of every column, or `nil` where the source does not specify one.
    public let alignments: [Alignment?]
    public let header: [[MarkdownInline]]

    /// The body rows. Every row has as many cells as ``alignments``.
    public let rows: [[[MarkdownInline]]]

    // MARK: - Initializers
    package init(alignments: [Alignment?], header: [[MarkdownInline]], rows: [[[MarkdownInline]]]) {
        self.alignments = alignments
        self.header = header
        self.rows = rows
    }
}

/// The content a footnote reference points to.
public struct MarkdownFootnote: Sendable, Hashable {
    // MARK: - Public Properties
    /// The position in the list of footnotes, starting at 1.
    public let number: Int
    public let label: String
    public let blocks: [MarkdownBlock]

    // MARK: - Initializers
    package init(number: Int, label: String, blocks: [MarkdownBlock]) {
        self.number = number
        self.label = label
        self.blocks = blocks
    }
}

/// A piece of text inside a block.
///
/// Later versions can add other cases, so a `switch` over them needs an `@unknown default`.
#if hasAttribute(nonexhaustive)
@nonexhaustive
#endif
public indirect enum MarkdownInline: Sendable, Hashable {
    case text(String)
    case code(String)
    case emphasis([MarkdownInline])
    case strong([MarkdownInline])
    case strikethrough([MarkdownInline])
    /// Text written as `<u>…</u>` or `<ins>…</ins>`.
    case underline([MarkdownInline])
    /// Text written as `<sub>…</sub>`.
    case `subscript`([MarkdownInline])
    /// Text written as `<sup>…</sup>`.
    case superscript([MarkdownInline])
    /// A key or a shortcut, written as `<kbd>…</kbd>`.
    case keyboardInput(String)
    case link(MarkdownLink)
    case image(MarkdownImage)
    /// A formula within a line of text. The associated value is the LaTeX source.
    case math(String)
    /// A formula written with the delimiters `$$…$$` or `\[…\]`. The associated value is the LaTeX source.
    ///
    /// It is shown separately from the text if it stands on its own line, and like ``math(_:)`` otherwise.
    case displayMath(String)
    /// A tag without a meaning, which is shown as text.
    ///
    /// ``MarkdownParsingOptions/parsesInlineHTML`` lists the tags that become other elements instead.
    case html(String)
    case footnoteReference(number: Int, label: String)
    /// A line ending in the source that is rendered as a space.
    case softBreak
    /// A line ending that stays visible, also written as `<br>`.
    case lineBreak
}

/// A link and the text that opens it.
public struct MarkdownLink: Sendable, Hashable {
    // MARK: - Public Properties
    /// The address as it is written in the source. It does not have to be a valid one.
    public let destination: String
    public let title: String?
    public let content: [MarkdownInline]

    /// The ``destination`` as a URL, or `nil` if it is not a valid one.
    ///
    /// The address comes from the text and can lead anywhere, so check it before you open it. Without a scheme, such as in
    /// `page.html`, only you know what it refers to.
    public var url: URL? { URL(string: destination) }

    // MARK: - Initializers
    package init(destination: String, title: String?, content: [MarkdownInline]) {
        self.destination = destination
        self.title = title
        self.content = content
    }
}

/// An image as it is written in the source. A view loads it when it is needed.
public struct MarkdownImage: Sendable, Hashable {
    // MARK: - Public Properties
    public let source: String
    public let title: String?

    /// The description of the image. Assistive technologies read it, and it is shown if the image cannot be loaded or images
    /// are turned off.
    public let alternativeText: String

    // MARK: - Initializers
    package init(source: String, title: String?, alternativeText: String) {
        self.source = source
        self.title = title
        self.alternativeText = alternativeText
    }
}
