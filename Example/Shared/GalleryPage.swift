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
    case tables
    case wideTables = "wide-tables"
    case images
    case math
    case footnotes
    case thematicBreaks = "thematic-breaks"
    case html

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
        case .tables: "Tables"
        case .wideTables: "Wide Tables"
        case .images: "Images"
        case .math: "Math"
        case .footnotes: "Footnotes"
        case .thematicBreaks: "Thematic Breaks"
        case .html: "Raw HTML"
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
        case .tables: "tablecells"
        case .wideTables: "arrow.left.and.right"
        case .images: "photo"
        case .math: "function"
        case .footnotes: "textformat.superscript"
        case .thematicBreaks: "minus"
        case .html: "chevron.left.slash.chevron.right"
        }
    }

    var source: String { markdown(named: "gallery-\(rawValue)") }
}
