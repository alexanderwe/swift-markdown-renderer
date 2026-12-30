internal import cmark_gfm

/// Records which part of the source every piece of the rendered text comes from.
///
/// Most documents never need this, so it only happens when a source is parsed again to convert a range.
final class TextRunRecorder {
    struct Run: Equatable {
        /// The UTF-16 range relative to the beginning of the block.
        var text: Range<Int>
        /// The UTF-8 range in the whole source.
        var source: Range<Int>
        /// Whether the text appears in the source exactly as it is rendered. Otherwise it is only known as a whole.
        var isVerbatim: Bool
    }

    // MARK: - Public Properties
    private(set) var runs: [MarkdownBlock.ID: [Run]] = [:]

    // MARK: - Methods
    func record(_ runs: [Run], for block: MarkdownBlock.ID) {
        self.runs[block, default: []] += runs
    }
}

/// Finds the source of the lines in a block of code or HTML.
struct LineRunBuilder {
    // MARK: - Public Properties
    private(set) var runs: [TextRunRecorder.Run] = []

    // MARK: - Private Properties
    private var textLength = 0
    private var previousEnd: Int?

    // MARK: - Methods
    /// - Parameters:
    ///   - text: The rendered line.
    ///   - line: The offset at which the line starts in the source, and its content.
    mutating func append(_ text: Substring, line: (start: Int, bytes: Slice<UnsafeBufferPointer<UInt8>>)) {
        let isVerbatim = line.bytes.count >= text.utf8.count && line.bytes.suffix(text.utf8.count).elementsEqual(text.utf8)
        let end = line.start + line.bytes.count
        let start = isVerbatim ? end - text.utf8.count : line.start
        if let previousEnd {
            runs.append(TextRunRecorder.Run(
                text: textLength ..< textLength + 1,
                source: previousEnd ..< start,
                isVerbatim: false,
            ))
            textLength += 1
        }
        let length = text.utf16.count
        if length > 0 {
            runs.append(TextRunRecorder.Run(
                text: textLength ..< textLength + length,
                source: start ..< end,
                isVerbatim: isVerbatim,
            ))
        }
        textLength += length
        previousEnd = end
    }
}

/// Finds the source of the inlines in a paragraph, heading or table cell.
///
/// cmark reports positions for most inlines, but some of them are wrong. Every position is therefore checked by comparing the
/// text, and otherwise searched behind the previous inline.
struct InlineRunBuilder {
    typealias Node = UnsafeMutablePointer<cmark_node>

    // MARK: - Public Properties
    private(set) var runs: [TextRunRecorder.Run] = []
    /// Whether the source of all inlines was found.
    private(set) var isComplete = true

    // MARK: - Private Properties
    /// The text cmark has parsed, without the prefixes of lists and quotes.
    private let content: UnsafeBufferPointer<UInt8>
    /// The offset in the source for every byte of `content`.
    private let sourceOffsets: [Int]
    private let lineStarts: [Int]
    private let startLine: Int
    private let startColumn: Int
    private var textLength: Int
    private var position = 0
    /// Whether backslashes and entities have a meaning, which is not the case in code and HTML.
    private var hasEscapes = true

    // MARK: - Initializers
    init(block: Node, content: UnsafeBufferPointer<UInt8>, sourceOffsets: [Int], textStart: Int) {
        self.content = content
        self.sourceOffsets = sourceOffsets
        self.textLength = textStart
        self.lineStarts = [0] + content.indices.filter { content[$0] == UInt8(ascii: "\n") }.map { $0 + 1 }
        self.startLine = Int(block.pointee.start_line)
        self.startColumn = Int(block.pointee.start_column + block.pointee.internal_offset)
    }

    // MARK: - Methods
    /// Records an inline without children.
    mutating func append(_ node: Node, renderedLength: Int) {
        switch cmark_node_get_type(node) {
        case CMARK_NODE_TEXT, CMARK_NODE_CODE, CMARK_NODE_HTML_INLINE:
            hasEscapes = cmark_node_get_type(node) == CMARK_NODE_TEXT
            appendText(node.pointee.as.literal.bytes, at: start(of: node))
        case CMARK_NODE_SOFTBREAK, CMARK_NODE_LINEBREAK:
            guard let newline = content[position...].firstIndex(of: UInt8(ascii: "\n")) else { return fail(renderedLength) }
            appendWhole(position ..< newline + 1, length: renderedLength)
        default:
            // Images and footnote references are shown as something else than their source.
            guard let start = start(of: node), let end = offset(line: node.pointee.end_line, column: node.pointee.end_column),
                  start < end, "![".utf8.contains(content[start])
            else { return fail(renderedLength) }
            appendWhole(start ..< end, length: renderedLength)
        }
    }

    /// Records a part of a text whose beginning or end is not shown.
    mutating func append(_ text: UnsafeBufferPointer<UInt8>, of node: Node) {
        hasEscapes = true
        let omitted = node.pointee.as.literal.bytes.baseAddress.flatMap { start in text.baseAddress.map { $0 - start } } ?? 0
        appendText(text, at: start(of: node).map { $0 + omitted })
    }

    /// Records a tag that is shown as a line break, or skips one that is not shown at all.
    mutating func append(tag node: Node, renderedLength: Int) {
        let tag = node.pointee.as.literal.bytes
        hasEscapes = false
        guard let start = firstMatch(tag, at: start(of: node)) else { return fail(renderedLength) }
        if renderedLength > 0 {
            appendWhole(start ..< start + tag.count, length: renderedLength)
        }
        position = start + tag.count
    }

    private mutating func fail(_ length: Int) {
        isComplete = false
        textLength += length
    }

    private mutating func appendWhole(_ range: Range<Int>, length: Int, isVerbatim: Bool = false) {
        let source = sourceOffsets[range.lowerBound] ..< sourceOffsets[range.upperBound - 1] + 1
        let text = textLength ..< textLength + length
        textLength += length
        position = range.upperBound
        if isVerbatim, let last = runs.last, last.isVerbatim, last.text.upperBound == text.lowerBound,
           last.source.upperBound == source.lowerBound
        {
            runs[runs.count - 1].text = last.text.lowerBound ..< text.upperBound
            runs[runs.count - 1].source = last.source.lowerBound ..< source.upperBound
        } else {
            runs.append(TextRunRecorder.Run(text: text, source: source, isVerbatim: isVerbatim))
        }
    }

    // MARK: Text
    private mutating func appendText(_ text: UnsafeBufferPointer<UInt8>, at start: Int?) {
        if let start = firstMatch(text, at: start) {
            appendMatchingText(text, at: start)
        } else {
            fail(SourceMask.pieces(text).reduce(0) { $0 + $1.renderedLength })
        }
    }

    /// - Parameter start: Where the text should be according to cmark.
    private func firstMatch(_ text: UnsafeBufferPointer<UInt8>, at start: Int?) -> Int? {
        let candidates = [start, position].compactMap(\.self).filter { $0 >= position }
        return candidates.first { matches(text, at: $0) }
            ?? (position ..< max(position, content.count)).first { matches(text, at: $0) }
    }

    private func matches(_ text: UnsafeBufferPointer<UInt8>, at start: Int) -> Bool {
        var textIndex = 0
        var contentIndex = start
        while textIndex < text.count {
            guard let match = nextMatch(text, textIndex, contentIndex) else { return false }
            textIndex += match.textCount
            contentIndex += match.contentCount
        }
        return true
    }

    /// Compares the next character. Escaped characters and entities are longer in the source than in the text.
    private func nextMatch(
        _ text: UnsafeBufferPointer<UInt8>,
        _ textIndex: Int,
        _ contentIndex: Int,
    ) -> (textCount: Int, contentCount: Int)? {
        guard contentIndex < content.count else { return nil }
        let byte = content[contentIndex]
        if hasEscapes, byte == UInt8(ascii: "\\"), contentIndex + 1 < content.count, content[contentIndex + 1] == text[textIndex],
           cmark_ispunct(CChar(bitPattern: text[textIndex])) != 0
        {
            return (1, 2)
        }
        if hasEscapes, byte == UInt8(ascii: "&"), let match = matchEntity(text, textIndex, contentIndex) {
            return match
        }
        return byte == text[textIndex] || (byte == UInt8(ascii: "\n") && text[textIndex] == UInt8(ascii: " ")) ? (1, 1) : nil
    }

    private func matchEntity(
        _ text: UnsafeBufferPointer<UInt8>,
        _ textIndex: Int,
        _ contentIndex: Int,
    ) -> (textCount: Int, contentCount: Int)? {
        var entity = cmark_strbuf()
        cmark_strbuf_init(cmark_get_default_mem_allocator(), &entity, 0)
        defer { cmark_strbuf_free(&entity) }
        let rest = UnsafeBufferPointer(rebasing: content[(contentIndex + 1)...])
        let length = houdini_unescape_ent(&entity, rest.baseAddress, bufsize_t(rest.count))
        let characters = UnsafeBufferPointer(start: entity.ptr, count: Int(entity.size))
        guard length > 0, text[textIndex...].starts(with: characters) else { return nil }
        return (characters.count, Int(length) + 1)
    }

    private mutating func appendMatchingText(_ text: UnsafeBufferPointer<UInt8>, at start: Int) {
        position = start
        var textIndex = 0
        var formula = SourceMask.nextFormula(in: text, from: 0)?.range
        while textIndex < text.count {
            if let range = formula, range.lowerBound == textIndex {
                appendWhole(position ..< position + range.count, length: 1)
                textIndex = range.upperBound
                formula = SourceMask.nextFormula(in: text, from: textIndex)?.range
                continue
            }
            guard let match = nextMatch(text, textIndex, position) else { return }
            let isVerbatim = match == (1, 1) && content[position] == text[textIndex] && text[textIndex] >= UInt8(ascii: " ")
            // Whole characters are easier to count than bytes.
            let characterCount = isVerbatim ? utf8Length(of: text[textIndex]) : match.textCount
            let characters = text[textIndex ..< min(textIndex + characterCount, text.count)]
            appendWhole(
                position ..< min(position + (isVerbatim ? characterCount : match.contentCount), content.count),
                length: SourceMask.unmask(UnsafeBufferPointer(rebasing: characters)).utf16.count,
                isVerbatim: isVerbatim,
            )
            textIndex += characterCount
        }
    }

    private func utf8Length(of byte: UInt8) -> Int {
        byte < 0xC0 ? 1 : byte < 0xE0 ? 2 : byte < 0xF0 ? 3 : 4
    }

    // MARK: Positions
    private func start(of node: Node) -> Int? {
        offset(line: node.pointee.start_line, column: node.pointee.start_column - 1)
    }

    private func offset(line: Int32, column: Int32) -> Int? {
        let index = Int(line) - startLine
        guard lineStarts.indices.contains(index) else { return nil }
        let offset = lineStarts[index] + Int(column) - startColumn + 1
        return (0 ... content.count).contains(offset) ? offset : nil
    }
}

extension SourceMask.Piece {
    fileprivate var renderedLength: Int {
        switch self {
        case let .text(text): text.utf16.count
        case .formula: MarkdownInline.attachmentCharacter.utf16.count
        }
    }
}

extension TreeConverter {
    /// Records the source of a paragraph, heading or table cell.
    ///
    /// - Parameters:
    ///   - block: The block that contains the text, which starts at `textStart`.
    ///   - lines: The source of every line, or of a larger part around it.
    func recordInlines(
        _ inlines: [MarkdownInline],
        of node: Node,
        depth: Int,
        in block: MarkdownBlock.ID,
        lines: [Range<Int>],
        fallback: Range<Int>,
        textStart: Int = 0,
    ) {
        guard let textRunRecorder else { return }
        let text = inlines.renderedText.utf16
        let length = text.count
        let content = UnsafeBufferPointer(start: node.pointee.content.ptr, count: Int(node.pointee.content.size))
        // Images and formulas beyond the limit are shown as text, which the builder does not know about.
        let mayBeLimited = text.count { $0 == 0xFFFC } >= Self.maximumAttachmentCount
        if !mayBeLimited, let sourceOffsets = sourceOffsets(of: content, in: lines) {
            var builder = InlineRunBuilder(block: node, content: content, sourceOffsets: sourceOffsets, textStart: textStart)
            appendChildren(of: node, depth: depth, to: &builder)
            if builder.isComplete, builder.runs.last?.text.upperBound ?? textStart == textStart + length {
                return textRunRecorder.record(builder.runs, for: block)
            }
        }
        let run = TextRunRecorder.Run(text: textStart ..< textStart + length, source: fallback, isVerbatim: false)
        textRunRecorder.record([run], for: block)
    }

    private func appendChildren(of node: Node, depth: Int, to builder: inout InlineRunBuilder) {
        if let parts = parts(of: node, depth: depth) {
            return append(parts, depth: depth, to: &builder)
        }
        for child in children(of: node) {
            append(child, depth: depth, to: &builder)
        }
    }

    private func append(_ parts: [InlinePart], depth: Int, to builder: inout InlineRunBuilder) {
        for part in parts {
            switch part {
            case let .node(node): append(node, depth: depth, to: &builder)
            case let .text(node, text): builder.append(text, of: node)
            case let .lineBreak(tag): builder.append(tag: tag, renderedLength: 1)
            case let .element(_, opening, closing, children):
                builder.append(tag: opening, renderedLength: 0)
                append(children, depth: depth + 1, to: &builder)
                builder.append(tag: closing, renderedLength: 0)
            }
        }
    }

    private func append(_ node: Node, depth: Int, to builder: inout InlineRunBuilder) {
        let isLeaf = [
            CMARK_NODE_TEXT, CMARK_NODE_CODE, CMARK_NODE_HTML_INLINE, CMARK_NODE_SOFTBREAK, CMARK_NODE_LINEBREAK,
            CMARK_NODE_IMAGE,
        ].contains(type(of: node))
        if type(of: node) == CMARK_NODE_FOOTNOTE_REFERENCE {
            let label = cmark_node_parent_footnote_def(node).map { string($0.pointee.as.literal) } ?? ""
            builder.append(node, renderedLength: String(footnoteNumbers[label] ?? 0).utf16.count)
        } else if isLeaf {
            builder.append(node, renderedLength: 1)
        } else {
            appendChildren(of: node, depth: depth + 1, to: &builder)
        }
    }

    /// Finds the offset in the document for every byte of a text, or returns `nil` if it differs from the source.
    private func sourceOffsets(of content: UnsafeBufferPointer<UInt8>, in lines: [Range<Int>]) -> [Int]? {
        var offsets: [Int] = []
        // The text can end with a line ending, behind which nothing follows.
        let contentLines = content.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).prefix(lines.count)
        for (contentLine, line) in zip(contentLines, lines) {
            guard let positions = positions(of: contentLine, in: line) else { return nil }
            offsets += positions.map { offset + $0 }
            offsets.append(offset + line.upperBound)
        }
        return offsets.count >= content.count ? offsets : nil
    }

    private func positions(of text: Slice<UnsafeBufferPointer<UInt8>>, in range: Range<Int>) -> [Int]? {
        if range.count >= text.count, source[range].suffix(text.count).elementsEqual(text) {
            return Array(range.suffix(text.count))
        }
        for start in range {
            var positions: [Int] = []
            var position = start
            for byte in text {
                // Pipes in table cells are written as `\|`, but cmark removes the backslash before it parses the cell.
                if byte == UInt8(ascii: "|"), position + 1 < range.upperBound, source[position] == UInt8(ascii: "\\") {
                    position += 1
                }
                guard position < range.upperBound, source[position] == byte else { break }
                positions.append(position)
                position += 1
            }
            if positions.count == text.count { return positions }
        }
        return nil
    }

    /// Records the source of code or HTML, which is rendered line by line.
    func recordLines(_ text: String, in block: MarkdownBlock.ID, firstLine: Int) {
        guard let textRunRecorder else { return }
        var builder = LineRunBuilder()
        for (index, line) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let range = lineStart(firstLine + index) ..< lineEnd(firstLine + index)
            builder.append(line, line: (offset + range.lowerBound, source[range]))
        }
        textRunRecorder.record(builder.runs, for: block)
    }

    /// Splits a line of a table into the source of its cells.
    ///
    /// The first element is empty or consists of the characters in front of the table if the line starts with a separator.
    func cellRanges(inLine line: Int) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var start = lineStart(line)
        var position = start
        while position < lineEnd(line) {
            if source[position] == UInt8(ascii: "\\") {
                position += 1
            } else if source[position] == UInt8(ascii: "|") {
                ranges.append(start ..< position)
                start = position + 1
            }
            position += 1
        }
        ranges.append(start ..< max(start, lineEnd(line)))
        return ranges
    }
}
