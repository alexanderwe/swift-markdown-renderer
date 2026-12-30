internal import cmark_gfm
internal import cmark_gfm_extensions

/// Converts the syntax tree of cmark into values.
struct TreeConverter {
    typealias Node = UnsafeMutablePointer<cmark_node>

    private struct Position {
        let startLine: Int
        let range: Range<Int>
        /// Whether the block does not depend on the line before it.
        var isSelfContained = true
    }

    // MARK: - Public Properties
    /// How many images and formulas a paragraph or a table cell can have. The others are shown as text.
    ///
    /// Each one needs much more memory than a word. No text for people comes close to this number, but a hostile one could
    /// bring down an app with a few kilobytes.
    static let maximumAttachmentCount = 1000

    let source: UnsafeBufferPointer<UInt8>
    /// The position of `source` in the whole document.
    let offset: Int
    let parsesInlineHTML: Bool
    let textRunRecorder: TextRunRecorder?

    private(set) var footnoteNumbers: [String: Int]

    // MARK: - Private Properties
    private let documentLength: Int
    /// The number of lines cmark has read in front of `source`.
    private let preambleLineCount: Int
    /// The offset in `source` at which every line starts.
    private let lineStarts: [Int]
    private let context: FinishedContext
    private var linkSize = 0
    /// The number of images and formulas in the current paragraph or table cell.
    private var attachmentCount = 0

    // MARK: - Initializers
    init(
        source: UnsafeBufferPointer<UInt8>,
        offset: Int,
        documentLength: Int,
        preambleLineCount: Int,
        context: FinishedContext,
        parsesInlineHTML: Bool,
        textRunRecorder: TextRunRecorder?,
    ) {
        self.source = source
        self.offset = offset
        self.documentLength = documentLength
        self.preambleLineCount = preambleLineCount
        self.context = context
        self.parsesInlineHTML = parsesInlineHTML
        self.textRunRecorder = textRunRecorder
        self.footnoteNumbers = context.footnoteNumbers

        var starts = [0]
        for index in source.indices {
            // A carriage return is a line ending of its own unless a newline follows.
            if source[index] == UInt8(ascii: "\n")
                ||
                (source[index] == UInt8(ascii: "\r") &&
                    !(index + 1 < source.count && source[index + 1] == UInt8(ascii: "\n")))
            {
                starts.append(index + 1)
            }
        }
        self.lineStarts = starts
    }

    // MARK: - Methods

    // MARK: Top level
    mutating func convert(_ root: Node) -> ParsedFragment {
        var fragment = ParsedFragment()
        var content: [Node] = []
        var definitions = Set<Node>()
        for node in children(of: root) {
            if isInPreamble(node) {
                definitions.formUnion(children(of: node).compactMap(cmark_node_parent_footnote_def))
            } else if type(of: node) != CMARK_NODE_FOOTNOTE_DEFINITION {
                content.append(node)
            }
        }
        // cmark moves footnotes to the end. They are converted in source order, because the order of references gives them their
        // numbers. A label that is defined twice belongs to the first definition, the other one is not in this set.
        var footnotes = definitions
            .filter { !isInPreamble($0) }
            .sorted { ($0.pointee.start_line, $0.pointee.start_column) < ($1.pointee.start_line, $1.pointee.start_column) }[...]

        for node in content {
            let position = position(of: node)
            while let footnote = footnotes.first, Int(footnote.pointee.start_line) < position.startLine {
                append(footnotes.removeFirst(), to: &fragment)
            }
            let id = MarkdownBlock.ID(path: [context.blockCount + fragment.blocks.count])
            let mark = ParsedFragment.Mark(
                lineStart: offset + lineStart(position.startLine),
                isSelfContained: position.isSelfContained,
                footnoteCount: footnoteNumbers.count,
                linkSize: linkSize,
            )
            guard let kind = kind(of: node, id: id, depth: 0) else { continue }
            fragment.blocks.append(MarkdownBlock(id: id, kind: kind, sourceRange: position.range))
            fragment.marks.append(mark)
        }
        for footnote in footnotes {
            append(footnote, to: &fragment)
        }
        fragment.footnoteNumbers = footnoteNumbers
        fragment.linkSize = linkSize
        return fragment
    }

    private func isInPreamble(_ node: Node) -> Bool {
        (1 ... preambleLineCount).contains(Int(node.pointee.start_line))
    }

    private mutating func append(_ footnote: Node, to fragment: inout ParsedFragment) {
        // Counting backwards keeps footnotes apart from other blocks, so that both keep their identity when text is appended.
        let id = MarkdownBlock.ID(path: [-1 - context.footnotes.count - fragment.footnotes.count])
        var range = position(of: footnote).range
        // cmark reports the position behind the label.
        let lineStart = lineStart(Int(footnote.pointee.start_line))
        let line = lineStart ..< max(lineStart, min(range.lowerBound - offset, source.count))
        if let marker = source[line].lastIndex(of: UInt8(ascii: "[")) {
            range = offset + marker ..< max(range.upperBound, offset + marker)
        }
        fragment.footnotes.append(FootnoteDefinition(
            id: id,
            label: string(footnote.pointee.as.literal),
            blocks: blocks(in: footnote, parent: id, depth: 0),
            sourceRange: range,
        ))
    }

    // MARK: Blocks
    private mutating func block(_ node: Node, id: MarkdownBlock.ID, depth: Int) -> MarkdownBlock? {
        let range = position(of: node).range
        guard depth < BlockParser.maximumDepth else {
            let text = (range.lowerBound - offset ..< range.upperBound - offset).clamped(to: source.indices)
            let content = SourceMask.unmask(UnsafeBufferPointer(rebasing: source[text]))
            return MarkdownBlock(id: id, kind: .paragraph([.text(content)]), sourceRange: range)
        }
        guard let kind = kind(of: node, id: id, depth: depth) else { return nil }
        return MarkdownBlock(id: id, kind: kind, sourceRange: range)
    }

    private mutating func kind(of node: Node, id: MarkdownBlock.ID, depth: Int) -> MarkdownBlock.Kind? {
        switch type(of: node) {
        case CMARK_NODE_PARAGRAPH:
            if let latex = displayFormula(in: node) {
                return .math(latex)
            }
            return .paragraph(inlines(inBlock: node, id: id, depth: depth))
        case CMARK_NODE_HEADING:
            let level = Int(cmark_node_get_heading_level(node))
            return .heading(MarkdownHeading(level: level, content: inlines(inBlock: node, id: id, depth: depth)))
        case CMARK_NODE_BLOCK_QUOTE:
            return .blockQuote(blocks(in: node, parent: id, depth: depth))
        case CMARK_NODE_LIST:
            return .list(list(node, id: id, depth: depth))
        case CMARK_NODE_CODE_BLOCK:
            let codeBlock = codeBlock(node)
            let isFenced = node.pointee.as.code.fenced != 0
            recordLines(codeBlock.code, in: id, firstLine: Int(node.pointee.start_line) + (isFenced ? 1 : 0))
            return .codeBlock(codeBlock)
        case CMARK_NODE_HTML_BLOCK:
            let html = string(node.pointee.as.literal).trimmingSuffix("\n")
            guard !containsOnlyLineBreaks(html) else { return .paragraph([]) }
            recordLines(html, in: id, firstLine: Int(node.pointee.start_line))
            return .html(html)
        case CMARK_NODE_THEMATIC_BREAK:
            return .thematicBreak
        default:
            return isExtension(node, "table") ? .table(table(node, id: id, depth: depth)) : nil
        }
    }

    private mutating func blocks(in node: Node, parent: MarkdownBlock.ID, depth: Int) -> [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        for child in children(of: node) {
            if let block = block(child, id: parent.appending(result.count), depth: depth + 1) {
                result.append(block)
            }
        }
        return result
    }

    private mutating func list(_ node: Node, id: MarkdownBlock.ID, depth: Int) -> MarkdownList {
        var items: [MarkdownList.Item] = []
        for item in children(of: node) {
            let checkbox: MarkdownList.Checkbox? =
                if isExtension(item, "tasklist") {
                    cmark_gfm_extensions_get_tasklist_item_checked(item) ? .checked : .unchecked
                } else {
                    nil
                }
            items.append(MarkdownList.Item(
                checkbox: checkbox,
                blocks: blocks(in: item, parent: id.appending(items.count), depth: depth),
            ))
        }
        return MarkdownList(
            start: cmark_node_get_list_type(node) == CMARK_ORDERED_LIST ? Int(cmark_node_get_list_start(node)) : nil,
            isLoose: cmark_node_get_list_tight(node) == 0,
            items: items,
        )
    }

    private func codeBlock(_ node: Node) -> MarkdownCodeBlock {
        let language = string(node.pointee.as.code.info).split(whereSeparator: \.isWhitespace).first.map(String.init)
        return MarkdownCodeBlock(language: language, code: string(node.pointee.as.code.literal).trimmingSuffix("\n"))
    }

    private mutating func table(_ node: Node, id: MarkdownBlock.ID, depth: Int) -> MarkdownTable {
        let columnCount = Int(cmark_gfm_extensions_get_table_columns(node))
        let rawAlignments = cmark_gfm_extensions_get_table_alignments(node)
        let alignments: [MarkdownTable.Alignment?] = (0 ..< columnCount).map { column in
            switch rawAlignments?[column] {
            case UInt8(ascii: "l"): .leading
            case UInt8(ascii: "c"): .center
            case UInt8(ascii: "r"): .trailing
            default: nil
            }
        }
        var rows: [[[MarkdownInline]]] = []
        for row in children(of: node) {
            var cells: [[MarkdownInline]] = []
            for cell in children(of: row).prefix(columnCount) {
                attachmentCount = 0
                cells.append(inlineChildren(of: cell, depth: depth))
            }
            cells.append(contentsOf: Array(repeating: [], count: columnCount - cells.count))
            rows.append(cells)
        }
        if textRunRecorder != nil {
            recordCells(rows, of: node, id: id, depth: depth)
        }
        let header = rows.isEmpty ? [] : rows.removeFirst()
        return MarkdownTable(alignments: alignments, header: header, rows: rows)
    }

    private func recordCells(_ rows: [[[MarkdownInline]]], of table: Node, id: MarkdownBlock.ID, depth: Int) {
        var textStart = 0
        for (rowIndex, (row, cells)) in zip(children(of: table), rows).enumerated() {
            // The second line is the one that separates the header from the other rows.
            let line = headerLine(of: table) + (rowIndex == 0 ? 0 : rowIndex + 1)
            let ranges = cellRanges(inLine: line)
            let isFirstEmpty = source[ranges[0]].allSatisfy { " \t>".utf8.contains($0) }
            for (index, (cell, inlines)) in zip(children(of: row), cells).enumerated() {
                let range = ranges[min(index + (isFirstEmpty ? 1 : 0), ranges.count - 1)]
                recordInlines(
                    inlines,
                    of: cell,
                    depth: depth,
                    in: id,
                    lines: [range],
                    fallback: offset + range.lowerBound ..< offset + range.upperBound,
                    textStart: textStart,
                )
                textStart += inlines.renderedText.utf16.count + 1
            }
        }
    }

    /// The formula in a paragraph that contains nothing else.
    private func displayFormula(in paragraph: Node) -> String? {
        guard let text = paragraph.pointee.first_child, text.pointee.next == nil, type(of: text) == CMARK_NODE_TEXT,
              text.pointee.as.literal.bytes.first == SourceMask.open,
              case let pieces = SourceMask.pieces(text.pointee.as.literal.bytes), pieces.count == 1,
              case let .formula(latex, true) = pieces[0]
        else { return nil }
        return latex
    }

    // MARK: Inlines
    /// Converts the text of a paragraph or heading.
    private mutating func inlines(inBlock node: Node, id: MarkdownBlock.ID, depth: Int) -> [MarkdownInline] {
        attachmentCount = 0
        let inlines = inlineChildren(of: node, depth: depth)
        if textRunRecorder != nil {
            let lastLine = lastTextLine(of: node)
            // Counting from the end is necessary because cmark removes link definitions from the beginning of a paragraph.
            let content = UnsafeBufferPointer(start: node.pointee.content.ptr, count: Int(node.pointee.content.size))
            let lineCount = max(1, content.split(separator: UInt8(ascii: "\n")).count)
            recordInlines(
                inlines,
                of: node,
                depth: depth,
                in: id,
                lines: (lastLine - lineCount + 1 ... lastLine).map { lineStart($0) ..< lineEnd($0) },
                fallback: position(of: node).range,
            )
        }
        return inlines
    }

    private mutating func inlineChildren(of node: Node, depth: Int) -> [MarkdownInline] {
        if let parts = parts(of: node, depth: depth) {
            return inlines(parts, depth: depth)
        }
        var result: [MarkdownInline] = []
        for child in children(of: node) {
            append(child, depth: depth, to: &result)
        }
        return result
    }

    private mutating func inlines(_ parts: [InlinePart], depth: Int) -> [MarkdownInline] {
        var result: [MarkdownInline] = []
        for part in parts {
            switch part {
            case let .node(node): append(node, depth: depth, to: &result)
            case let .text(_, text): appendText(text, to: &result)
            case .lineBreak: result.append(.lineBreak)
            case let .element(element, _, _, children):
                result += element.inlines(containing: inlines(children, depth: depth + 1))
            }
        }
        return result
    }

    private mutating func append(_ node: Node, depth: Int, to result: inout [MarkdownInline]) {
        if type(of: node) == CMARK_NODE_TEXT {
            appendText(node.pointee.as.literal.bytes, to: &result)
        } else if let inline = inline(node, depth: depth + 1) {
            result.append(inline)
        }
    }

    private mutating func appendText(_ bytes: UnsafeBufferPointer<UInt8>, to result: inout [MarkdownInline]) {
        for piece in SourceMask.pieces(bytes) {
            switch piece {
            case let .formula(latex, isDisplay):
                if canAddAttachment() {
                    result.append(isDisplay ? .displayMath(latex) : .math(latex))
                } else {
                    result.appendText(latex)
                }
            case let .text(text):
                result.appendText(text)
            }
        }
    }

    /// Counts an image or a formula. Returns `false` if there are too many of them already.
    private mutating func canAddAttachment() -> Bool {
        attachmentCount += 1
        return attachmentCount <= Self.maximumAttachmentCount
    }

    private mutating func inline(_ node: Node, depth: Int) -> MarkdownInline? {
        guard depth < BlockParser.maximumDepth else {
            return .text(plainText(of: node))
        }
        switch type(of: node) {
        case CMARK_NODE_CODE: return .code(string(node.pointee.as.literal))
        case CMARK_NODE_HTML_INLINE: return .html(string(node.pointee.as.literal))
        case CMARK_NODE_SOFTBREAK: return .softBreak
        case CMARK_NODE_LINEBREAK: return .lineBreak
        case CMARK_NODE_EMPH: return .emphasis(inlineChildren(of: node, depth: depth))
        case CMARK_NODE_STRONG: return .strong(inlineChildren(of: node, depth: depth))
        case CMARK_NODE_LINK:
            linkSize += Int(node.pointee.as.link.url.len + node.pointee.as.link.title.len)
            return .link(MarkdownLink(
                destination: string(node.pointee.as.link.url),
                title: title(of: node),
                content: inlineChildren(of: node, depth: depth),
            ))
        case CMARK_NODE_IMAGE:
            linkSize += Int(node.pointee.as.link.url.len + node.pointee.as.link.title.len)
            guard canAddAttachment() else { return .text(plainText(of: node)) }
            return .image(MarkdownImage(
                source: string(node.pointee.as.link.url),
                title: title(of: node),
                alternativeText: plainText(of: node),
            ))
        case CMARK_NODE_FOOTNOTE_REFERENCE:
            let label = cmark_node_parent_footnote_def(node).map { string($0.pointee.as.literal) } ?? ""
            let number = footnoteNumbers[label] ?? footnoteNumbers.count + 1
            footnoteNumbers[label] = number
            return .footnoteReference(number: number, label: label)
        default:
            return isExtension(node, "strikethrough") ? .strikethrough(inlineChildren(of: node, depth: depth)) : nil
        }
    }

    /// Collects the text below a node without recursion, so it is safe at any depth.
    private func plainText(of node: Node) -> String {
        guard let iterator = cmark_iter_new(node) else { return "" }
        defer { cmark_iter_free(iterator) }
        var result = ""
        while true {
            let event = cmark_iter_next(iterator)
            if event == CMARK_EVENT_DONE { return result }
            guard event == CMARK_EVENT_ENTER, let current = cmark_iter_get_node(iterator) else { continue }
            switch type(of: current) {
            case CMARK_NODE_TEXT, CMARK_NODE_CODE, CMARK_NODE_HTML_INLINE: result += string(current.pointee.as.literal)
            case CMARK_NODE_SOFTBREAK, CMARK_NODE_LINEBREAK: result += " "
            default: break
            }
        }
    }

    // MARK: Node access
    func children(of node: Node) -> some Sequence<Node> {
        sequence(state: node.pointee.first_child) { next in
            defer { next = next?.pointee.next }
            return next
        }
    }

    func type(of node: Node) -> cmark_node_type {
        cmark_node_get_type(node)
    }

    /// Whether a node belongs to a syntax extension and has the given type.
    ///
    /// The type constants of the extensions are mutable C globals, which Swift 6 cannot access safely.
    private func isExtension(_ node: Node, _ name: StaticString) -> Bool {
        guard node.pointee.extension != nil, let type = cmark_node_get_type_string(node) else { return false }
        return strcmp(type, name.utf8Start) == 0
    }

    private func title(of node: Node) -> String? {
        let title = string(node.pointee.as.link.title)
        return title.isEmpty ? nil : title
    }

    func string(_ chunk: cmark_chunk) -> String {
        SourceMask.unmask(chunk.bytes)
    }

    // MARK: Source positions
    private func position(of node: Node) -> Position {
        let startLine = startLine(of: node)
        let end: Int
        var start = offset(line: startLine, column: Int(node.pointee.start_column) - 1)
        if let table = tableCutOff(from: node) {
            start = offset(line: startLine, column: Int(table.pointee.start_column) - 1)
            end = offset + lineEnd(headerLine(of: table) - 1)
        } else if isClosedByNextLine(node) {
            end = offset + lineEnd(Int(node.pointee.end_line) - 1)
        } else if let line = closingLine(ofHTML: node) {
            end = min(offset + lineEnd(line), documentLength)
        } else {
            end = offset(line: Int(node.pointee.end_line), column: Int(node.pointee.end_column))
        }
        return Position(
            startLine: startLine,
            range: start ..< max(start, end),
            isSelfContained: node.pointee.prev.flatMap(tableCutOff) == nil,
        )
    }

    private func lastTextLine(of node: Node) -> Int {
        if let table = tableCutOff(from: node) {
            return headerLine(of: table) - 1
        }
        guard type(of: node) == CMARK_NODE_HEADING, node.pointee.as.heading.setext else { return Int(node.pointee.end_line) }
        return Int(node.pointee.end_line) - (isClosedByNextLine(node) ? 2 : 1)
    }

    private func startLine(of node: Node) -> Int {
        if let table = tableCutOff(from: node) {
            return Int(table.pointee.start_line)
        }
        return node.pointee.prev.flatMap(tableCutOff).map(headerLine) ?? Int(node.pointee.start_line)
    }

    /// Returns the table whose header was part of a paragraph, because there is no blank line between them.
    ///
    /// The table extension assigns the position of the paragraph to the table and none to the paragraph.
    private func tableCutOff(from paragraph: Node) -> Node? {
        paragraph.pointee.start_line == 0 ? paragraph.pointee.next : nil
    }

    private func headerLine(of table: Node) -> Int {
        // A table ends with the header, the line below it and one line for every other row.
        Int(table.pointee.end_line) - children(of: table).reduce(0) { count, _ in count + 1 }
    }

    /// Whether cmark reports the line behind a block as its end.
    ///
    /// This happens to blocks that usually end with a certain line, if it is only the next line that closes them.
    private func isClosedByNextLine(_ node: Node) -> Bool {
        let line = Int(node.pointee.end_line)
        guard line > Int(node.pointee.start_line) else { return false }
        let text = source[lineStart(line) ..< lineEnd(line)].drop { " \t>".utf8.contains($0) }
        switch type(of: node) {
        case CMARK_NODE_HEADING where node.pointee.as.heading.setext:
            let underline = text.first.map { first in text.drop { $0 == first } }
            guard let underline, "=-".utf8.contains(text[text.startIndex]),
                  underline.allSatisfy({ " \t".utf8.contains($0) }) else
            {
                return true
            }
            return node.pointee.next.map(startLine) == line
        case CMARK_NODE_CODE_BLOCK where node.pointee.as.code.fenced != 0:
            let code = node.pointee.as.code
            let lastLineOfCode = Int(node.pointee.start_line) + code.literal.bytes.count { $0 == UInt8(ascii: "\n") }
            return line > lastLineOfCode && text.prefix { $0 == code.fence_char }.count < code.fence_length
        default:
            return false
        }
    }

    /// The last line of HTML that ends at a certain text, such as a comment. cmark reports the one before.
    private func closingLine(ofHTML node: Node) -> Int? {
        guard type(of: node) == CMARK_NODE_HTML_BLOCK else { return nil }
        let lineEndings = node.pointee.as.literal.bytes.dropLast().count { $0 == UInt8(ascii: "\n") }
        let line = Int(node.pointee.start_line) + lineEndings
        return line > Int(node.pointee.end_line) ? line : nil
    }

    /// Converts a position into an offset in the document. `line` counts from 1 and includes the preamble, `column` from 0.
    private func offset(line: Int, column: Int) -> Int {
        let position = lineStart(line) + max(0, column)
        // The end is not at the same offset if the source was closed provisionally.
        return position >= source.count ? documentLength : min(offset + position, documentLength)
    }

    func lineStart(_ line: Int) -> Int {
        let index = line - 1 - preambleLineCount
        guard index < lineStarts.count else { return source.count }
        return index < 0 ? 0 : lineStarts[index]
    }

    /// The offset of the line ending.
    func lineEnd(_ line: Int) -> Int {
        let start = lineStart(line)
        return source[start ..< lineStart(line + 1)].lastIndex { $0 != UInt8(ascii: "\n") && $0 != UInt8(ascii: "\r") }
            .map { $0 + 1 } ?? start
    }
}

extension [MarkdownInline] {
    /// cmark splits text at special characters. Merging keeps the tree small.
    fileprivate mutating func appendText(_ text: String) {
        guard case var .text(merged) = last else { return append(.text(text)) }
        // Without the element, the text is not copied for every piece.
        removeLast()
        merged += text
        append(.text(merged))
    }
}

extension String {
    fileprivate func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
