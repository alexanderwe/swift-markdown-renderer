#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

/// Some rows of a table. Every cell has a text layout of its own.
///
/// The offsets are the same as in ``MarkdownSegment/TableChunk/renderedText``, with a tab after a cell and a line break after a
/// row. Backgrounds and lines are not a part of ``draw(in:dirtyRect:environment:)``, see ``background(reveals:displayScale:)``.
final class TableUnitContent: UnitContent {
    struct Cell: Sendable {
        // MARK: - Public Properties
        let row: Int
        let column: Int
        /// The range relative to the beginning of the segment.
        let range: NSRange
        /// The area of the cell including the lines above and in front of it, so there are no gaps between the cells.
        let frame: CGRect
        let text: TextUnitContent
        let textOrigin: CGPoint
        let key: UnitKey

        // MARK: - Methods
        /// Whether the cell contains an offset, counting the position behind its last character.
        func contains(_ offset: Int) -> Bool {
            range.location <= offset && offset <= NSMaxRange(range)
        }

        fileprivate func documentRects(_ rects: [CGRect]) -> [CGRect] {
            rects.map { $0.offsetBy(dx: textOrigin.x, dy: textOrigin.y) }
        }

        /// The part of a range inside of this cell, relative to its beginning.
        fileprivate func relativeRange(_ range: NSRange) -> NSRange {
            let start = max(range.location, self.range.location)
            let end = min(NSMaxRange(range), NSMaxRange(self.range))
            return NSRange(location: start - self.range.location, length: max(0, end - start))
        }
    }

    // MARK: - Public Properties
    let size: CGSize
    let firstBaseline: CGFloat
    let drawingBounds: CGRect
    let reusableWidths: ClosedRange<CGFloat>
    let attachments: [UnitAttachment]

    let format: TableFormat
    let isRightToLeft: Bool
    /// The area of the table, which can be narrower than the available width.
    let frame: CGRect
    /// The cells row by row in reading order.
    let cells: [Cell]

    // MARK: - Private Properties
    /// The bottom edges of the rows.
    private let rowEdges: [CGFloat]
    /// The background without streaming animations for the display scale it was last asked for.
    @MainActor private var background: (displayScale: CGFloat, shapes: [BackgroundShape])?

    // MARK: - Initializers
    init(_ chunk: MarkdownSegment.TableChunk, format: TableFormat, key: UnitKey, factory: UnitContentFactory) {
        self.format = format
        self.isRightToLeft = key.identity.isRightToLeft
        let alignment = factory.style.style.alignment
        let x = Self.origin(of: format.width, in: key.width, alignment: alignment, isRightToLeft: isRightToLeft)

        var cells: [Cell] = []
        cells.reserveCapacity(chunk.rows.count * format.columnCount)
        var rowEdges: [CGFloat] = []
        var y = format.isFirst ? format.borderSpace : 0
        var offset = 0
        for (row, inlines) in chunk.rows.enumerated() {
            let rowLayout = RowLayout(inlines, row: row, format: format, key: key, factory: factory)
            let separator = format.separator(aboveRow: row).space
            let height = separator + rowLayout.height
            var leading = format.borderSpace
            for (column, cell) in rowLayout.cells.enumerated() {
                let padding = cell.format.padding
                let width = format.columnWidths[column]
                let spacing = column > 0 ? format.columnSpacing : 0
                let left = isRightToLeft ? format.width - leading - spacing - width : leading
                let range = NSRange(location: offset, length: cell.text.text.string.length)
                cells.append(Cell(
                    row: row,
                    column: column,
                    range: range,
                    frame: CGRect(x: x + left, y: y, width: width + spacing, height: height),
                    text: cell.text,
                    textOrigin: CGPoint(
                        x: x + (isRightToLeft ? left + padding.trailing : left + spacing + padding.leading),
                        y: y + separator + cell.top,
                    ),
                    key: cell.key,
                ))
                leading += spacing + width
                // Skips the tab or line break behind the cell.
                offset = NSMaxRange(range) + 1
            }
            y += height
            rowEdges.append(y)
        }
        y += format.isLast ? format.borderSpace : 0

        self.cells = cells
        self.rowEdges = rowEdges
        self.size = CGSize(width: format.width, height: y)
        self.frame = CGRect(x: x, y: 0, width: format.width, height: y)
        self.firstBaseline = cells.first.map { $0.textOrigin.y + $0.text.firstBaseline } ?? 0
        self.drawingBounds = cells
            .filter { $0.range.length > 0 }
            .reduce(frame) { $0.union($1.text.drawingBounds.offsetBy(dx: $1.textOrigin.x, dy: $1.textOrigin.y)) }
            .integral
        // A table at the left edge stays there in any width. All others depend on the available width.
        self.reusableWidths = isRightToLeft || alignment != .leading ? key.width ... key.width : 0 ... .infinity
        self.attachments = cells.flatMap { cell in
            cell.text.attachments.map { attachment in
                UnitAttachment(
                    source: attachment.source,
                    label: attachment.label,
                    offset: cell.range.location + attachment.offset,
                    frame: attachment.frame.offsetBy(dx: cell.textOrigin.x, dy: cell.textOrigin.y),
                    isPlaceholder: attachment.isPlaceholder,
                )
            }
        }
    }

    // MARK: - Methods
    /// The left edge of a table. If it is wider than the available space, it scrolls or overflows instead.
    private static func origin(
        of width: CGFloat,
        in available: CGFloat,
        alignment: TextAlignment,
        isRightToLeft: Bool,
    ) -> CGFloat {
        let space = max(0, available - width)
        return switch alignment {
        case .leading: isRightToLeft ? space : 0
        case .center: (space / 2).rounded(.down)
        case .trailing: isRightToLeft ? 0 : space
        }
    }

    /// The keys of the cells in the last row whose text is different in a newer version of the chunk.
    func outdatedCells(replacedBy chunk: MarkdownSegment.TableChunk) -> [UnitKey] {
        cells.suffix(format.columnCount).compactMap { cell in
            guard cell.row < chunk.rows.count, case let .paragraph(inlines) = cell.key.identity.content,
                  chunk.rows[cell.row][cell.column] != inlines
            else { return nil }
            return cell.key
        }
    }

    // MARK: Drawing
    @MainActor
    func draw(in context: CGContext, dirtyRect: CGRect, environment: DrawingEnvironment) {
        for cell in cells where cell.range.length > 0 {
            let dirtyRect = dirtyRect.offsetBy(dx: -cell.textOrigin.x, dy: -cell.textOrigin.y)
            guard cell.text.drawingBounds.intersects(dirtyRect) else { continue }
            var environment = environment
            environment.reveals = environment.reveals.relative(to: cell.range)
            environment.highlightColors = environment.highlightColors.relative(to: cell.range)
            environment.textColor = format.cell(row: cell.row, column: cell.column).foreground
            context.saveGState()
            context.translateBy(x: cell.textOrigin.x, y: cell.textOrigin.y)
            cell.text.draw(in: context, dirtyRect: dirtyRect, environment: environment)
            context.restoreGState()
        }
    }

    @MainActor
    func background(reveals: [Reveal], displayScale: CGFloat) -> [BackgroundShape] {
        guard reveals.isEmpty else { return backgroundShapes(reveals: reveals, displayScale: displayScale) }
        if let background, background.displayScale == displayScale { return background.shapes }
        let shapes = backgroundShapes(reveals: [], displayScale: displayScale)
        background = (displayScale, shapes)
        return shapes
    }

    // MARK: Positions
    /// The cell that contains an offset. A separator belongs to the cell in front of it.
    func cell(at offset: Int) -> Cell? {
        let index = cells.partitioningIndex { $0.range.location > offset }
        return index > 0 ? cells[index - 1] : cells.first
    }

    /// The cell that is closest to a point.
    func cell(closestTo point: CGPoint) -> Cell? {
        guard !cells.isEmpty else { return nil }
        let row = min(rowEdges.partitioningIndex { $0 > point.y }, rowEdges.count - 1)
        let columns = cells[row * format.columnCount ..< (row + 1) * format.columnCount]
        return columns.min { $0.distance(to: point.x) < $1.distance(to: point.x) }
    }

    @MainActor
    func textOffset(closestTo point: CGPoint) -> Int {
        guard let cell = cell(closestTo: point) else { return 0 }
        let point = CGPoint(x: point.x - cell.textOrigin.x, y: point.y - cell.textOrigin.y)
        return cell.range.location + cell.text.textOffset(closestTo: point)
    }

    @MainActor
    func selectionRects(for range: NSRange) -> [CGRect] {
        selectionRects(for: range, startsBefore: false, endsAfter: false)
    }

    /// The areas to highlight for a selection: whole cells, or the characters if the selection starts or ends within a cell.
    ///
    /// - Parameters:
    ///   - startsBefore: Whether the selection starts before this content.
    ///   - endsAfter: Whether the selection ends after this content.
    @MainActor
    func selectionRects(for range: NSRange, startsBefore: Bool, endsAfter: Bool) -> [CGRect] {
        let end = NSMaxRange(range)
        var result: [CGRect] = []
        for cell in cells[cells.partitioningIndex { NSMaxRange($0.range) >= range.location }...] {
            guard cell.range.location <= end else { break }
            let isCovered = range.location <= cell.range.location && end >= NSMaxRange(cell.range)
            let reachesBeyond = range.location < cell.range.location || end > NSMaxRange(cell.range)
                || cell.range.location == 0 && startsBefore || NSMaxRange(cell.range) == end && endsAfter
            if isCovered, reachesBeyond {
                // Cells next to each other in the same row are one area.
                if let last = result.last, last.minY == cell.frame.minY, last.height == cell.frame.height {
                    result[result.count - 1] = last.union(cell.frame)
                } else {
                    result.append(cell.frame)
                }
            } else {
                result += cell.documentRects(cell.text.selectionRects(for: cell.relativeRange(range)))
            }
        }
        return result
    }

    @MainActor
    func textRects(for range: NSRange) -> [CGRect] {
        cells[cells.partitioningIndex { NSMaxRange($0.range) > range.location }...]
            .prefix { $0.range.location < NSMaxRange(range) }
            .flatMap { $0.documentRects($0.text.textRects(for: $0.relativeRange(range))) }
    }

    @MainActor
    func caretRect(at offset: Int) -> CGRect {
        guard let cell = cell(at: offset) else { return .zero }
        return cell.text.caretRect(at: min(offset - cell.range.location, cell.range.length))
            .offsetBy(dx: cell.textOrigin.x, dy: cell.textOrigin.y)
    }

    /// The vertical position of the line above or below a caret, within its cell or in the next row.
    ///
    /// Returns `nil` if there is no other line in this content.
    @MainActor
    func line(nextTo caret: CGRect, isBelow: Bool) -> CGFloat? {
        guard let cell = cell(closestTo: CGPoint(x: caret.minX, y: caret.midY)) else { return nil }
        let y = (isBelow ? caret.maxY + 1 : caret.minY - 1)
        if (cell.textOrigin.y ..< cell.textOrigin.y + cell.text.size.height).contains(y) { return y }
        let row = cell.row + (isBelow ? 1 : -1)
        guard rowEdges.indices.contains(row) else { return nil }
        let next = cells[row * format.columnCount + cell.column]
        return isBelow ? next.textOrigin.y + 1 : next.textOrigin.y + next.text.size.height - 1
    }

    // MARK: Links
    @MainActor
    func link(at point: CGPoint) -> UnitLink? {
        guard let cell = cell(closestTo: point), cell.frame.contains(point) else { return nil }
        return cell.text.link(at: CGPoint(x: point.x - cell.textOrigin.x, y: point.y - cell.textOrigin.y)).map(cell.link)
    }

    @MainActor
    func links() -> [UnitLink] {
        cells.flatMap { cell in cell.text.links().map(cell.link) }
    }
}

extension TableUnitContent.Cell {
    fileprivate func distance(to x: CGFloat) -> CGFloat {
        max(0, frame.minX - x, x - frame.maxX)
    }

    /// The same link with a range relative to the beginning of the segment.
    fileprivate func link(_ link: UnitLink) -> UnitLink {
        UnitLink(
            destination: link.destination,
            range: NSRange(location: range.location + link.range.location, length: link.range.length),
        )
    }
}

/// The texts of a row and their vertical positions.
private struct RowLayout {
    struct Cell {
        let text: TextUnitContent
        let key: UnitKey
        let format: TableCellFormat
        /// The distance between the text and the upper edge of the row.
        var top: CGFloat

        /// The height of the row that this cell needs.
        var neededHeight: CGFloat { top + text.size.height + format.padding.bottom }
    }

    // MARK: - Public Properties
    let cells: [Cell]
    let height: CGFloat

    // MARK: - Initializers
    init(_ row: [[MarkdownInline]], row index: Int, format: TableFormat, key: UnitKey, factory: UnitContentFactory) {
        var cells = row.enumerated().map { column, inlines in
            let cellFormat = format.cell(row: index, column: column)
            let text = factory.cell(
                inlines,
                format: cellFormat,
                isQuoted: key.identity.isQuoted,
                isRightToLeft: key.identity.isRightToLeft,
                width: max(1, format.columnWidths[column] - cellFormat.horizontalPadding),
            )
            return Cell(text: text.content, key: text.key, format: cellFormat, top: cellFormat.padding.top)
        }

        // Text of different sizes has to stand on the same line. A line with an image is not a line of text, though.
        let maximumBaseline = 2 * factory.style.bodyMetrics.ascent
        let aligned = cells.indices.filter { index in
            let cell = cells[index]
            return cell.format.appearance.verticalAlignment == .top && !cell.text.isEmpty
                && cell.text.firstBaseline <= maximumBaseline
        }
        let baseline = aligned.map { cells[$0].top + cells[$0].text.firstBaseline }.max() ?? 0
        for index in aligned {
            // Whole numbers keep the text sharp.
            cells[index].top = (baseline - cells[index].text.firstBaseline).rounded()
        }

        // An empty line is a little higher than one with text, so it only counts if there is nothing else.
        let filled = cells.filter { !$0.text.isEmpty }
        height = (filled.isEmpty ? cells : filled).map(\.neededHeight).max()?.rounded(.up) ?? 0
        for index in cells.indices {
            let space = height - cells[index].neededHeight
            switch cells[index].format.appearance.verticalAlignment {
            case .top: break
            case .center: cells[index].top = (cells[index].top + space / 2).rounded()
            case .bottom: cells[index].top = (cells[index].top + space).rounded()
            }
        }
        self.cells = cells
    }
}

extension UnitContentFactory {
    /// Lays out the text of a cell in the same way as a paragraph, so cells with an equal text share their layout.
    ///
    /// - Parameter width: The space for the text, or `nil` to find out how much it needs.
    func cell(
        _ inlines: [MarkdownInline],
        format: TableCellFormat,
        isQuoted: Bool,
        isRightToLeft: Bool,
        width: CGFloat? = nil,
    ) -> (content: TextUnitContent, key: UnitKey) {
        let style = width == nil ? format.measuringStyle : format.textStyle
        let content = MarkdownSegment.Content.paragraph(inlines)
        let key = UnitKey(
            identity: UnitKey.Identity(
                content: content,
                isQuoted: isQuoted,
                isRightToLeft: isRightToLeft,
                attachments: content.knownSizes(style: style, in: attachmentSizes),
                style: style.id.text,
            ),
            width: width ?? 1_000_000,
        )
        if let known = cache.contents(for: [key])[0] as? TextUnitContent { return (known, key) }
        let composer = TextComposer(
            style: style,
            isQuoted: isQuoted,
            isRightToLeft: isRightToLeft,
            width: key.width,
            attachmentSizes: attachmentSizes,
        )
        let new = TextUnitContent(composer.paragraph(inlines), width: key.width)
        cache.insert(new, for: key, textLength: new.text.string.length)
        return (new, key)
    }
}
#endif
