package import Foundation

/// The smallest part of a document that is laid out, cached and drawn on its own.
///
/// Flattening the block tree keeps every layout small. While streaming, only the last segments change.
package struct MarkdownSegment: Sendable, Hashable, Identifiable {
    package struct ID: Sendable, Hashable {
        // MARK: - Public Properties
        package let block: MarkdownBlock.ID
        /// The index of the chunk if a block is split into several segments.
        package let part: Int

        // MARK: - Initializers
        package init(block: MarkdownBlock.ID, part: Int = 0) {
            self.block = block
            self.part = part
        }
    }

    package enum Content: Sendable, Hashable {
        case paragraph([MarkdownInline])
        case heading(level: Int, [MarkdownInline])
        case code(CodeChunk)
        case table(TableChunk)
        case math(String)
        case html(String)
        case thematicBreak
    }

    /// A run of lines of a code block. Long blocks are split so that appending a line stays cheap.
    package struct CodeChunk: Sendable, Hashable {
        // MARK: - Public Properties
        package let language: String?
        package let code: String
        package let isFirst: Bool
        package let isLast: Bool

        // MARK: - Initializers
        package init(language: String?, code: String, isFirst: Bool, isLast: Bool) {
            self.language = language
            self.code = code
            self.isFirst = isFirst
            self.isLast = isLast
        }
    }

    /// Some rows of a table. Long tables are split like code blocks, so that appending a row stays cheap.
    package struct TableChunk: Sendable, Hashable {
        // MARK: - Public Properties
        /// The alignment of every column, or `nil` where the source does not specify one.
        package let alignments: [MarkdownTable.Alignment?]
        /// The cells of every row. The first row of the first chunk is the header.
        package let rows: [[[MarkdownInline]]]
        /// The index of the first row in the table.
        package let firstRow: Int
        package let isLast: Bool

        package var isFirst: Bool { firstRow == 0 }

        // MARK: - Initializers
        package init(alignments: [MarkdownTable.Alignment?], rows: [[[MarkdownInline]]], firstRow: Int, isLast: Bool) {
            self.alignments = alignments
            self.rows = rows
            self.firstRow = firstRow
            self.isLast = isLast
        }
    }

    /// An element that surrounds a segment and is drawn around or next to it.
    package enum Container: Sendable, Hashable {
        case blockQuote(MarkdownBlock.ID)
        /// `marker` is only set on the first segment of an item.
        case listItem(MarkdownBlock.ID, marker: Marker?, isLoose: Bool)
        case footnote(MarkdownBlock.ID, marker: Marker?)
    }

    package enum Marker: Sendable, Hashable {
        /// `level` is the nesting depth of the list, starting at 0.
        case bullet(level: Int)
        case number(Int)
        case checkbox(MarkdownList.Checkbox)
    }

    // MARK: - Public Properties
    package let id: ID
    package let content: Content

    /// The surrounding elements from the outermost to the innermost.
    package let containers: [Container]

    /// The UTF-16 range of this segment in ``MarkdownDocument/text``.
    ///
    /// The attributed string built for a segment must have exactly this length.
    package let textRange: NSRange

    /// Whether there can be images or formulas in the content.
    ///
    /// Long documents have thousands of segments, and most of them contain none. This is known without searching them.
    package let mayContainAttachments: Bool

    // MARK: - Initializers
    package init(
        id: ID,
        content: Content,
        containers: [Container],
        textRange: NSRange,
        mayContainAttachments: Bool = true,
    ) {
        self.id = id
        self.content = content
        self.containers = containers
        self.textRange = textRange
        self.mayContainAttachments = mayContainAttachments
    }
}

/// Flattens blocks into segments and collects their text.
///
/// Appending a block never changes earlier segments, so the segments of a streamed document grow with it.
struct SegmentBuilder: Sendable {
    // MARK: - Public Properties
    /// The number of lines in one ``MarkdownSegment/CodeChunk``.
    static let linesPerCodeChunk = 64

    /// The approximate number of cells in one ``MarkdownSegment/TableChunk``.
    static let cellsPerTableChunk = 60

    private(set) var segments: [MarkdownSegment] = []
    private(set) var text = ""

    // MARK: - Private Properties
    /// The length of `text` in UTF-16 code units.
    private var length = 0

    // MARK: - Methods
    mutating func append(_ blocks: some Sequence<MarkdownBlock>) {
        for block in blocks {
            append(block, containers: [], listLevel: 0)
        }
    }

    private mutating func append(_ block: MarkdownBlock, containers: [MarkdownSegment.Container], listLevel: Int) {
        switch block.kind {
        case let .paragraph(inlines):
            append(inlines, block: block, containers: containers)
        case let .heading(heading):
            let content = MarkdownSegment.Content.heading(level: heading.level, heading.content)
            emit(content, text: heading.content.renderedText, block: block, containers: containers)
        case let .codeBlock(code):
            append(code, block: block, containers: containers)
        case let .table(table):
            append(table, block: block, containers: containers)
        case let .math(latex):
            emit(.math(latex), text: MarkdownInline.attachmentCharacter, block: block, containers: containers)
        case let .html(html):
            emit(.html(html), text: html, block: block, containers: containers)
        case .thematicBreak:
            emit(.thematicBreak, text: "", block: block, containers: containers)
        case let .blockQuote(children):
            for child in children {
                append(child, containers: containers + [.blockQuote(block.id)], listLevel: listLevel)
            }
        case let .list(list):
            append(list, block: block, containers: containers, listLevel: listLevel)
        case let .footnote(footnote):
            append(footnote.blocks, of: block, containers: containers, listLevel: listLevel) { isFirst in
                .footnote(block.id, marker: isFirst ? .number(footnote.number) : nil)
            }
        }
    }

    private mutating func append(
        _ list: MarkdownList,
        block: MarkdownBlock,
        containers: [MarkdownSegment.Container],
        listLevel: Int,
    ) {
        for (index, item) in list.items.enumerated() {
            let itemID = block.id.appending(index)
            let marker: MarkdownSegment.Marker =
                if let checkbox = item.checkbox {
                    .checkbox(checkbox)
                } else if let start = list.start {
                    .number(start + index)
                } else {
                    .bullet(level: listLevel)
                }
            append(item.blocks, of: block, itemID: itemID, containers: containers, listLevel: listLevel + 1) { isFirst in
                .listItem(itemID, marker: isFirst ? marker : nil, isLoose: list.isLoose)
            }
        }
    }

    /// Appends the children of a container whose marker belongs to the first segment.
    private mutating func append(
        _ children: [MarkdownBlock],
        of block: MarkdownBlock,
        itemID: MarkdownBlock.ID? = nil,
        containers: [MarkdownSegment.Container],
        listLevel: Int,
        container: (_ isFirst: Bool) -> MarkdownSegment.Container,
    ) {
        guard !children.isEmpty else {
            // An empty item still shows its marker.
            let placeholder = MarkdownBlock(
                id: (itemID ?? block.id).appending(0),
                kind: .paragraph([]),
                sourceRange: block.sourceRange,
            )
            append(placeholder, containers: containers + [container(true)], listLevel: listLevel)
            return
        }
        for (index, child) in children.enumerated() {
            let start = segments.count
            append(child, containers: containers + [container(index == 0)], listLevel: listLevel)
            guard index == 0, segments.count > start + 1 else { continue }
            // The first child produced several segments, so the marker stays only on the first one.
            for position in (start + 1) ..< segments.count {
                var nested = segments[position].containers
                nested[containers.count] = container(false)
                segments[position] = MarkdownSegment(
                    id: segments[position].id,
                    content: segments[position].content,
                    containers: nested,
                    textRange: segments[position].textRange,
                    mayContainAttachments: segments[position].mayContainAttachments,
                )
            }
        }
    }

    /// Appends a paragraph. Display formulas on their own line become separate segments.
    private mutating func append(
        _ inlines: [MarkdownInline],
        block: MarkdownBlock,
        containers: [MarkdownSegment.Container],
    ) {
        // The line endings around the formulas become the separators of the segments. Both have a length of 1, so the
        // offsets within the block stay the same.
        let separators = inlines.indices.filter { index in
            inlines[index].isLineEnding
                && (inlines.isDisplayFormulaOnItsOwnLine(at: index - 1) || inlines.isDisplayFormulaOnItsOwnLine(at: index + 1))
        }
        var start = 0
        for (part, end) in (separators + [inlines.count]).enumerated() {
            let piece = Array(inlines[start ..< end])
            if !separators.isEmpty, piece.count == 1, case let .displayMath(latex) = piece[0] {
                emit(.math(latex), text: piece.renderedText, block: block, part: part, containers: containers)
            } else {
                emit(.paragraph(piece), text: piece.renderedText, block: block, part: part, containers: containers)
            }
            start = end + 1
        }
    }

    private mutating func append(
        _ block: MarkdownCodeBlock,
        block parent: MarkdownBlock,
        containers: [MarkdownSegment.Container],
    ) {
        let lines = block.code.split(separator: "\n", omittingEmptySubsequences: false)
        let count = max(1, (lines.count + SegmentBuilder.linesPerCodeChunk - 1) / SegmentBuilder.linesPerCodeChunk)
        for part in 0 ..< count {
            let lower = part * SegmentBuilder.linesPerCodeChunk
            let upper = min(lines.count, lower + SegmentBuilder.linesPerCodeChunk)
            let code = lines[lower ..< upper].joined(separator: "\n")
            let chunk = MarkdownSegment.CodeChunk(
                language: block.language,
                code: code,
                isFirst: part == 0,
                isLast: part == count - 1,
            )
            emit(.code(chunk), text: code, block: parent, part: part, containers: containers)
        }
    }

    private mutating func append(_ table: MarkdownTable, block: MarkdownBlock, containers: [MarkdownSegment.Container]) {
        let rows = [table.header] + table.rows
        // Depends on the number of columns only, because the finished chunks must not change when a row is added.
        let rowsPerChunk = min(max(1, Self.cellsPerTableChunk / max(1, table.alignments.count)), Self.cellsPerTableChunk / 2)
        for (part, start) in stride(from: 0, to: rows.count, by: rowsPerChunk).enumerated() {
            let end = min(rows.count, start + rowsPerChunk)
            let chunk = MarkdownSegment.TableChunk(
                alignments: table.alignments,
                rows: Array(rows[start ..< end]),
                firstRow: start,
                isLast: end == rows.count,
            )
            emit(.table(chunk), text: chunk.renderedText, block: block, part: part, containers: containers)
        }
    }

    private mutating func emit(
        _ content: MarkdownSegment.Content,
        text segmentText: String,
        block: MarkdownBlock,
        part: Int = 0,
        containers: [MarkdownSegment.Container],
    ) {
        if !segments.isEmpty {
            text += "\n"
            length += 1
        }
        let segmentLength = segmentText.utf16.count
        segments.append(MarkdownSegment(
            id: MarkdownSegment.ID(block: block.id, part: part),
            content: content,
            containers: containers,
            textRange: NSRange(location: length, length: segmentLength),
            mayContainAttachments: segmentText.utf8.containsAttachmentCharacter,
        ))
        text += segmentText
        length += segmentLength
    }
}

extension MarkdownInline {
    /// Stands in for images and formulas in the rendered text.
    package static let attachmentCharacter = "\u{FFFC}"

    /// Separates lines within a paragraph without starting a new one.
    package static let lineSeparator = "\u{2028}"

    /// The text shown for this element.
    ///
    /// The attributed string for a segment has to match this text character by character.
    package var renderedText: String {
        switch self {
        case let .text(text), let .code(text), let .html(text), let .keyboardInput(text): text
        case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
             let .subscript(children), let .superscript(children): children.renderedText
        case let .link(link): link.content.renderedText
        case .image, .math, .displayMath: Self.attachmentCharacter
        case let .footnoteReference(number, _): String(number)
        case .softBreak: " "
        case .lineBreak: Self.lineSeparator
        }
    }
}

extension MarkdownInline {
    fileprivate var isLineEnding: Bool {
        self == .softBreak || self == .lineBreak
    }
}

extension [MarkdownInline] {
    // MARK: - Public Properties
    package var renderedText: String {
        reduce(into: "") { $0 += $1.renderedText }
    }

    // MARK: - Methods
    fileprivate func isDisplayFormulaOnItsOwnLine(at index: Int) -> Bool {
        guard indices.contains(index), case .displayMath = self[index] else { return false }
        return (index == 0 || self[index - 1].isLineEnding) && (index == count - 1 || self[index + 1].isLineEnding)
    }
}

extension MarkdownSegment.TableChunk {
    /// The cells separated by tabs and the rows separated by newlines.
    package var renderedText: String {
        rows
            .map { row in row.map(\.renderedText).joined(separator: "\t") }
            .joined(separator: "\n")
    }
}

extension String.UTF8View {
    private static let attachmentCharacter = Array(MarkdownInline.attachmentCharacter.utf8)

    /// Much faster than `contains(_:)`, which matters for documents with a megabyte of text.
    fileprivate var containsAttachmentCharacter: Bool {
        withContiguousStorageIfAvailable { text in
            guard let start = text.baseAddress else { return false }
            return memmem(start, text.count, Self.attachmentCharacter, Self.attachmentCharacter.count) != nil
        } ?? true
    }
}
