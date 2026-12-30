#if !os(watchOS)
import Foundation
import MarkdownRendererCore

/// A whole table for assistive technologies. They must not notice that a long one consists of several segments.
struct AccessibleTable: Equatable {
    /// The position of a cell. The header is row 0.
    struct Position: Hashable {
        let row: Int
        let column: Int
    }

    // MARK: - Public Properties
    let columnCount: Int
    let rowCount: Int

    /// The first segment, which has the marker of a list item.
    var first: MarkdownSegment { segments[0] }

    var textRange: NSRange {
        segments.dropFirst().reduce(segments[0].textRange) { NSUnionRange($0, $1.textRange) }
    }

    /// The positions of all cells with a link in reading order.
    var positionsOfLinks: [Position] {
        segments.compactMap(\.tableChunk).flatMap { chunk in
            chunk.rows.enumerated().flatMap { row, cells in
                cells.indices.filter { cells[$0].containsLink }.map { Position(row: chunk.firstRow + row, column: $0) }
            }
        }
    }

    // MARK: - Private Properties
    private let segments: [MarkdownSegment]

    // MARK: - Initializers
    /// Returns `nil` if the segments are not the parts of a table.
    init?(_ segments: some Sequence<MarkdownSegment>) {
        self.segments = Array(segments)
        guard let last = self.segments.last?.tableChunk else { return nil }
        columnCount = last.alignments.count
        rowCount = last.firstRow + last.rows.count
    }

    // MARK: - Methods
    /// The text of a cell and its position in the document, in the form of a paragraph.
    func cell(at position: Position) -> MarkdownSegment? {
        guard (0 ..< rowCount).contains(position.row), (0 ..< columnCount).contains(position.column) else { return nil }
        let index = segments.partitioningIndex { ($0.tableChunk?.firstRow ?? 0) > position.row } - 1
        guard let chunk = segments[index].tableChunk else { return nil }
        let cells = chunk.rows[...(position.row - chunk.firstRow)].joined()
        let previous = cells.dropLast(columnCount - position.column)
        // There is a tab or a line break behind every cell.
        let start = previous.reduce(segments[index].textRange.location) { $0 + $1.renderedText.utf16.count + 1 }
        let content = chunk.rows[position.row - chunk.firstRow][position.column]
        return MarkdownSegment(
            id: segments[index].id,
            content: .paragraph(content),
            containers: [],
            textRange: NSRange(location: start, length: content.renderedText.utf16.count),
        )
    }

    /// The position of the cell that contains an offset in the document.
    func position(at offset: Int) -> Position? {
        let index = segments.partitioningIndex { $0.textRange.location > offset } - 1
        guard index >= 0, let chunk = segments[index].tableChunk else { return nil }
        var start = segments[index].textRange.location
        for (row, cells) in chunk.rows.enumerated() {
            for (column, cell) in cells.enumerated() {
                start += cell.renderedText.utf16.count + 1
                if offset < start { return Position(row: chunk.firstRow + row, column: column) }
            }
        }
        return nil
    }
}

extension MarkdownSegment {
    fileprivate var tableChunk: TableChunk? {
        if case let .table(chunk) = content { chunk } else { nil }
    }
}

extension [MarkdownSegment] {
    /// The segments that assistive technologies see as one element: all parts of a table, or a single segment.
    ///
    /// - Parameter blocks: More segments that belong together, because a view of the app is shown instead.
    func accessibilityGroups(joining blocks: [CustomBlock] = []) -> [Range<Int>] {
        let continuations = Set(blocks.flatMap { $0.segments.dropFirst() })
        var groups: [Range<Int>] = []
        for (index, segment) in enumerated() {
            let isContinuation = if case let .table(chunk) = segment.content { !chunk.isFirst }
            else { continuations.contains(index) }
            if isContinuation, let last = groups.popLast() {
                groups.append(last.lowerBound ..< index + 1)
            } else {
                groups.append(index ..< index + 1)
            }
        }
        return groups
    }
}

extension [MarkdownInline] {
    var containsLink: Bool {
        contains { inline in
            switch inline {
            case .link: true
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children): children.containsLink
            default: false
            }
        }
    }
}
#endif
