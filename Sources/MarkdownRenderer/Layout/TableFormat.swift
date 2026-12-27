#if !os(watchOS)
import CoreGraphics
import MarkdownCore
import SwiftUI

/// Everything apart from the text that determines how a chunk of a table looks.
///
/// It is part of the ``UnitKey``. A chunk therefore stays as it is while rows are added to its table, unless a column
/// gets wider or the style changes its mind.
struct TableFormat: Sendable, Hashable {
    let appearance: MarkdownTableAppearance
    /// The widths of the cells including their padding, from the first to the last column.
    let columnWidths: [CGFloat]
    /// The formats of the cells, row by row.
    let cells: [TableCellFormat]
    /// The number of rows above this chunk, but not more than two. Only the header and the line below it are special.
    let firstRow: Int
    let isLast: Bool

    var isFirst: Bool { firstRow == 0 }
    var columnCount: Int { columnWidths.count }

    /// The space for the border on every side.
    var borderSpace: CGFloat { appearance.border.space }
    var columnSpacing: CGFloat { appearance.columnSeparator.space }

    var width: CGFloat {
        Self.lineSpace(of: appearance, columnCount: columnCount) + columnWidths.reduce(0, +)
    }

    /// The width of everything that is not a cell.
    static func lineSpace(of appearance: MarkdownTableAppearance, columnCount: Int) -> CGFloat {
        2 * appearance.border.space + CGFloat(max(0, columnCount - 1)) * appearance.columnSeparator.space
    }

    /// The line above a row of this chunk.
    func separator(aboveRow row: Int) -> MarkdownTableLine? {
        switch firstRow + row {
        case 0: nil
        case 1: appearance.headerSeparator ?? appearance.rowSeparator
        default: appearance.rowSeparator
        }
    }

    func cell(row: Int, column: Int) -> TableCellFormat {
        cells[row * columnCount + column]
    }
}

extension MarkdownTableLine? {
    /// The space a line takes between two cells. Whole numbers keep the text on pixel boundaries.
    var space: CGFloat { self.map { max(0, $0.width).rounded(.up) } ?? 0 }
}

/// The appearance a style has chosen for some cells, together with the fonts for it.
///
/// ``LayoutCache`` returns the same instance for equal appearances, so comparing thousands of cells is fast.
final class TableCellFormat: Sendable, Hashable {
    /// The properties that influence the layout of the text. Changing only a color keeps it.
    struct TextFormat: Sendable, Hashable {
        /// See ``ResolvedStyle/ID/text``.
        let style: Int
        let font: Font?
        let weight: Font.Weight?
        let alignment: MarkdownTable.Alignment
    }

    let appearance: MarkdownTableCellAppearance
    /// The style for the text of the cell, whose body font and alignment are those of the cell.
    let textStyle: ResolvedStyle
    /// The same style with the default alignment, for finding out how much space a text needs.
    let measuringStyle: ResolvedStyle
    let background: PlatformColor?
    /// The text color, or `nil` for the color of the theme.
    let foreground: PlatformColor?

    init(_ appearance: MarkdownTableCellAppearance, textStyle: ResolvedStyle, measuringStyle: ResolvedStyle) {
        self.appearance = appearance
        self.textStyle = textStyle
        self.measuringStyle = measuringStyle
        self.background = appearance.background.map { PlatformColor($0) }
        self.foreground = appearance.foreground.map { PlatformColor($0) }
    }

    var padding: EdgeInsets { appearance.padding }
    var horizontalPadding: CGFloat { padding.leading + padding.trailing }
    var verticalPadding: CGFloat { padding.top + padding.bottom }

    static func == (lhs: TableCellFormat, rhs: TableCellFormat) -> Bool {
        lhs === rhs || (lhs.textStyle.id == rhs.textStyle.id && lhs.appearance == rhs.appearance)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(textStyle.id)
    }
}

extension MarkdownSegment.TableChunk {
    /// The font size of a cell, which also decides about the size of its formulas.
    func fontSize(row: Int, column: Int, style: ResolvedStyle) -> CGFloat {
        // The size of the whole table is not known here. A style can only recognize its last row, which is in the last chunk.
        let rowCount = firstRow + rows.count + (isLast ? 0 : 1)
        let appearance = style.style.tableStyle.cellAppearance(configuration: MarkdownTableCellConfiguration(
            row: firstRow + row,
            column: column,
            table: MarkdownTableConfiguration(rowCount: rowCount, columnCount: alignments.count),
            alignment: alignments[column],
        ))
        return appearance.font.map { style.style.resolve($0).pointSize } ?? style.bodyMetrics.pointSize
    }
}

extension RenderStyle {
    /// The style for the text of a cell, in which the font and the alignment of the cell are those of normal text.
    func cellStyle(font: Font?, weight: Font.Weight?, alignment: MarkdownTable.Alignment) -> RenderStyle {
        var style = self
        // They have no influence on the text, and equal styles share their fonts.
        style.tableStyle = AutomaticMarkdownTableStyle()
        style.tableLayout = .scrolls
        let font = font.map(resolve) ?? bodyFont
        style.bodyFont = weight.map { font.withWeight($0.coreTextValue, size: font.pointSize) } ?? font
        style.alignment =
            switch alignment {
            case .leading: .leading
            case .center: .center
            case .trailing: .trailing
            }
        return style
    }
}
#endif
