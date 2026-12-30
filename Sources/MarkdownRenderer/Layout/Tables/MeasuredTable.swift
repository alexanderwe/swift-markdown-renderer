#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Synchronization

/// The evaluated style of a table and the space its columns need. Does not depend on the available width.
struct MeasuredTable: Sendable {
    // MARK: - Public Properties
    let appearance: MarkdownTableAppearance
    /// The formats of all cells, row by row.
    let cells: [TableCellFormat]
    let columns: [TableColumn]

    // MARK: - Private Properties
    /// The number of cells in every column that are laid out to find the widest one.
    private static let maximumLayoutCount = 6

    // MARK: - Initializers
    /// - Parameter factory: Lays out the cells that could be the widest ones. Usually, they are used again for the table.
    init(_ chunks: [MarkdownSegment.TableChunk], isQuoted: Bool, factory: UnitContentFactory) {
        let rows = chunks.flatMap(\.rows)
        let columnCount = chunks.first?.alignments.count ?? 0
        let style = factory.style
        (self.appearance, self.cells) = Self.evaluate(
            style.style.tableStyle,
            rowCount: rows.count,
            alignments: chunks.first?.alignments ?? [],
            style: style,
            cache: factory.cache,
        )

        var measurer = TableTextMeasurer(attachmentSizes: factory.attachmentSizes)
        var columns: [TableColumn] = []
        for column in 0 ..< columnCount {
            var result = TableColumn(natural: 0, minimum: 0, smallest: 0)
            var bounds: [CGFloat] = []
            bounds.reserveCapacity(rows.count)
            for row in rows.indices {
                let format = cells[row * columnCount + column]
                let measurement = measurer.measure(rows[row][column], format: format)
                bounds.append(measurement.maximumWidth + format.horizontalPadding)
                result.minimum = max(result.minimum, measurement.minimumWidth + format.horizontalPadding)
                result.smallest = max(
                    result.smallest,
                    1.5 * format.textStyle.bodyMetrics.pointSize + format.horizontalPadding,
                )
            }

            // The estimates tell which cells to look at. As soon as a cell is wider than the others can be, it is the widest.
            for count in 0 ... rows.count {
                guard let row = bounds.indices.max(by: { bounds[$0] < bounds[$1] }), bounds[row] > result.natural else { break }
                guard count < Self.maximumLayoutCount else {
                    result.natural = bounds[row]
                    break
                }
                let format = cells[row * columnCount + column]
                let content = factory.cell(rows[row][column], format: format, isQuoted: isQuoted, isRightToLeft: false)
                    .content
                result.natural = max(result.natural, content.size.width + format.horizontalPadding)
                bounds[row] = 0
            }
            result.natural = result.natural.rounded(.up)
            result.minimum = min(result.minimum.rounded(.up), result.natural)
            result.smallest = min(result.smallest.rounded(.up), result.minimum)
            columns.append(result)
        }
        self.columns = columns
    }

    // MARK: - Methods
    /// Asks a style about all cells of a table.
    private static func evaluate(
        _ tableStyle: some MarkdownTableStyle,
        rowCount: Int,
        alignments: [MarkdownTable.Alignment?],
        style: ResolvedStyle,
        cache: LayoutCache,
    ) -> (MarkdownTableAppearance, [TableCellFormat]) {
        let table = MarkdownTableConfiguration(rowCount: rowCount, columnCount: alignments.count)
        var formats: [TableCellFormat] = []
        formats.reserveCapacity(rowCount * alignments.count)
        for row in 0 ..< rowCount {
            for (column, alignment) in alignments.enumerated() {
                let appearance = tableStyle.cellAppearance(configuration: MarkdownTableCellConfiguration(
                    row: row,
                    column: column,
                    table: table,
                    alignment: alignment,
                ))
                // Nearly always, a cell looks like the one above it, or like every other row.
                let isKnown = { (distance: Int) in
                    row >= distance && formats[formats.count - distance * alignments.count].appearance == appearance
                }
                if let distance = (1 ... 2).first(where: isKnown) {
                    formats.append(formats[formats.count - distance * alignments.count])
                } else {
                    formats.append(cache.tables.format(for: appearance, alignment: alignment, style: style, cache: cache))
                }
            }
        }
        return (tableStyle.tableAppearance(configuration: table), formats)
    }
}

extension UnitContentFactory {
    /// Returns the formats of all chunks of a table for an available width.
    ///
    /// - Parameter measures: Whether to measure the table if it is not known yet. Otherwise the result is `nil`.
    func tableFormats(
        for segments: ArraySlice<MarkdownSegment>,
        width: CGFloat,
        isQuoted: Bool,
        measures: Bool,
    ) -> [TableFormat]? {
        let chunks = segments.compactMap { segment in
            if case let .table(chunk) = segment.content { chunk } else { nil }
        }
        let key = TableCache.Key(
            chunks: chunks,
            style: style.id,
            attachments: segments.map { segment in
                segment.mayContainAttachments ? segment.content.knownSizes(style: style, in: attachmentSizes) : []
            },
        )
        let table = cache.tables.table(for: key)
            ?? (measures ? cache.tables.insert(MeasuredTable(chunks, isQuoted: isQuoted, factory: self), for: key) : nil)
        return table?.formats(for: chunks, width: width, style: style)
    }
}

extension MeasuredTable {
    fileprivate func formats(for chunks: [MarkdownSegment.TableChunk], width: CGFloat, style: ResolvedStyle) -> [TableFormat] {
        let lineSpace = TableFormat.lineSpace(of: appearance, columnCount: columns.count)
        let widths = columns.widths(
            fitting: width - lineSpace,
            limit: style.style.tableLayout == .wraps ? nil : Self.maximumColumnWidth(for: width, style: style),
        )
        return chunks.map { chunk in
            let first = chunk.firstRow * columns.count
            return TableFormat(
                appearance: appearance,
                columnWidths: widths,
                cells: Array(cells[first ..< first + chunk.rows.count * columns.count]),
                firstRow: min(chunk.firstRow, 2),
                isLast: chunk.isLast,
            )
        }
    }

    /// The width at which the text in a cell wraps if the table does not fit.
    ///
    /// The lines have about 45 characters, which is comfortable to read. On a phone, a cell also has to fit on the screen
    /// together with a part of the next one, otherwise reading it would mean scrolling back and forth for every line.
    private static func maximumColumnWidth(for width: CGFloat, style: ResolvedStyle) -> CGFloat {
        min(20 * style.bodyMetrics.pointSize, 0.7 * width).rounded()
    }
}

/// Remembers tables, because a layout is usually calculated for several widths in a row, and again for every change.
final class TableCache: Sendable {
    /// Everything that influences the width of the columns and the format of the cells.
    struct Key: Sendable, Hashable {
        // MARK: - Public Properties
        let chunks: [MarkdownSegment.TableChunk]
        let style: ResolvedStyle.ID
        let attachments: [[AttachmentMetrics?]]

        // MARK: - Methods
        func hash(into hasher: inout Hasher) {
            // While a table is received, only its last chunk changes. Comparing the others is faster than hashing them.
            hasher.combine(chunks.count)
            hasher.combine(chunks.last)
            hasher.combine(style)
        }
    }

    private struct FormatKey: Hashable {
        let style: Int
        let appearance: MarkdownTableCellAppearance
        let alignment: MarkdownTable.Alignment?
    }

    private struct Entry {
        let table: MeasuredTable
        var lastUse: Int
    }

    private struct State {
        var tables: [Key: Entry] = [:]
        var cellCount = 0
        var clock = 0
        var formats: [FormatKey: TableCellFormat] = [:]
        var styles: [TableCellFormat.TextFormat: ResolvedStyle] = [:]
    }

    // MARK: - Private Properties
    /// The number of cells of all tables. This is enough for a megabyte of text with many tables.
    private static let cellLimit = 50000

    private let state = Mutex(State())

    // MARK: - Methods
    func table(for key: Key) -> MeasuredTable? {
        state.withLock { state in
            state.clock += 1
            state.tables[key]?.lastUse = state.clock
            return state.tables[key]?.table
        }
    }

    func insert(_ table: MeasuredTable, for key: Key) -> MeasuredTable {
        state.withLock { state in
            state.clock += 1
            state.cellCount += table.cells.count - (state.tables[key]?.table.cells.count ?? 0)
            state.tables[key] = Entry(table: table, lastUse: state.clock)
            guard state.cellCount > Self.cellLimit else { return }
            // Sorting only pays off if there is room for some more tables afterwards.
            for (oldKey, entry) in state.tables.sorted(by: { $0.value.lastUse < $1.value.lastUse })
                where oldKey != key && state.cellCount > Self.cellLimit / 2
            {
                state.tables[oldKey] = nil
                state.cellCount -= entry.table.cells.count
            }
        }
        return table
    }

    fileprivate func format(
        for appearance: MarkdownTableCellAppearance,
        alignment: MarkdownTable.Alignment?,
        style: ResolvedStyle,
        cache: LayoutCache,
    ) -> TableCellFormat {
        let key = FormatKey(style: style.id.text, appearance: appearance, alignment: alignment)
        if let known = state.withLock({ $0.formats[key] }) { return known }
        let alignment = appearance.alignment ?? alignment ?? .leading
        let format = TableCellFormat(
            appearance,
            textStyle: textStyle(for: appearance, alignment: alignment, style: style, cache: cache),
            measuringStyle: textStyle(for: appearance, alignment: .leading, style: style, cache: cache),
        )
        return state.withLock { state in
            // A style can choose a color of its own for every cell, and change it continuously.
            if state.formats.count >= 1000 { state.formats = [:] }
            if let known = state.formats[key] { return known }
            state.formats[key] = format
            return format
        }
    }

    private func textStyle(
        for appearance: MarkdownTableCellAppearance,
        alignment: MarkdownTable.Alignment,
        style: ResolvedStyle,
        cache: LayoutCache,
    ) -> ResolvedStyle {
        let format = TableCellFormat.TextFormat(
            style: style.id.text,
            font: appearance.font,
            weight: appearance.fontWeight,
            alignment: alignment,
        )
        if let known = state.withLock({ $0.styles[format] }) { return known }
        let resolved = cache.resolvedStyle(for: style.style.cellStyle(
            font: appearance.font,
            weight: appearance.fontWeight,
            alignment: alignment,
        ))
        state.withLock { state in
            if state.styles.count >= 100 { state.styles = [:] }
            state.styles[format] = resolved
        }
        return resolved
    }
}
#endif
