/// One feature of Markdown with a document that shows it.
enum GalleryPage: String, CaseIterable, Identifiable, Hashable {
    case headings
    case paragraphs
    case emphasis
    case inlineCode = "inline-code"
    case links
    case unorderedLists = "unordered-lists"
    case orderedLists = "ordered-lists"
    case taskLists = "task-lists"
    case blockQuotes = "block-quotes"
    case codeBlocks = "code-blocks"
    case codeLanguages = "code-languages"
    case tables
    case wideTables = "wide-tables"
    case images
    case animatedImages = "animated-images"
    case math
    case footnotes
    case thematicBreaks = "thematic-breaks"
    case html

    // MARK: - Public Properties
    var id: Self { self }

    var title: String {
        switch self {
        case .headings: "Headings"
        case .paragraphs: "Paragraphs"
        case .emphasis: "Emphasis"
        case .inlineCode: "Inline Code"
        case .links: "Links"
        case .unorderedLists: "Unordered Lists"
        case .orderedLists: "Ordered Lists"
        case .taskLists: "Task Lists"
        case .blockQuotes: "Block Quotes"
        case .codeBlocks: "Code Blocks"
        case .codeLanguages: "Code Colors"
        case .tables: "Tables"
        case .wideTables: "Wide Tables"
        case .images: "Images"
        case .animatedImages: "Animated Images"
        case .math: "Math"
        case .footnotes: "Footnotes"
        case .thematicBreaks: "Thematic Breaks"
        case .html: "HTML"
        }
    }

    var systemImage: String {
        switch self {
        case .headings: "textformat.size"
        case .paragraphs: "text.alignleft"
        case .emphasis: "bold.italic.underline"
        case .inlineCode: "chevron.left.forwardslash.chevron.right"
        case .links: "link"
        case .unorderedLists: "list.bullet"
        case .orderedLists: "list.number"
        case .taskLists: "checklist"
        case .blockQuotes: "text.quote"
        case .codeBlocks: "curlybraces"
        case .codeLanguages: "paintpalette"
        case .tables: "tablecells"
        case .wideTables: "arrow.left.and.right"
        case .images: "photo"
        case .animatedImages: "photo.stack"
        case .math: "function"
        case .footnotes: "textformat.superscript"
        case .thematicBreaks: "minus"
        case .html: "chevron.left.slash.chevron.right"
        }
    }

    #if os(watchOS)
    /// Every cell is a view on watchOS, so the large table would need about 300 MB there.
    var source: String { markdown(named: "gallery-\(rawValue)") }
    #else
    var source: String {
        let source = markdown(named: "gallery-\(rawValue)")
        return self == .tables ? source + Self.largeTable : source
    }
    #endif

    // MARK: - Private Properties
    #if !os(watchOS)
    /// A table that is much larger than any screen, to see how it scrolls in both directions.
    private static let largeTable: String = {
        var generator = DocumentGenerator()
        return "\nThis table has 50 rows and 50 columns:\n\n\(generator.largeTable(rowCount: 50, columnCount: 50))\n"
    }()
    #endif
}
