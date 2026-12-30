#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI

/// Shows a table with its style. It scrolls horizontally if it is too wide, unless the ``MarkdownTableLayout`` says otherwise.
struct StackedTable: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTableStyle) private var style
    @Environment(\.markdownTableLayout) private var layout

    // MARK: - Public Properties
    /// All rows of the table.
    let table: MarkdownSegment.TableChunk

    // MARK: - Subviews
    var body: some View {
        ViewThatFits(in: .horizontal) {
            StackedGrid(table: table, style: style)
            switch layout {
            case .scrolls:
                ScrollView(.horizontal) {
                    StackedGrid(table: table, style: style, maximumColumnWidth: 160)
                }
            case .overflows:
                StackedGrid(table: table, style: style, maximumColumnWidth: 160)
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .wraps:
                StackedGrid(table: table, style: style)
            }
        }
    }
}

private struct StackedGrid: View {
    // MARK: - Public Properties
    let table: MarkdownSegment.TableChunk
    let style: any MarkdownTableStyle
    /// The width from which on text wraps. Without it, the table shrinks until it fits.
    var maximumColumnWidth: CGFloat?

    // MARK: - Subviews
    var body: some View {
        let configuration = MarkdownTableConfiguration(rowCount: table.rows.count, columnCount: table.alignments.count)
        let appearance = style.tableAppearance(configuration: configuration)
        let shape = RoundedRectangle(cornerRadius: appearance.cornerRadius)
        StackedTableLayout(columnCount: table.alignments.count, maximumColumnWidth: maximumColumnWidth) {
            // The rows never change their order, so their position identifies them.
            ForEach(Array(table.rows.enumerated()), id: \.offset) { row, cells in
                ForEach(Array(cells.enumerated()), id: \.offset) { column, inlines in
                    let cellAppearance = style.cellAppearance(configuration: MarkdownTableCellConfiguration(
                        row: row,
                        column: column,
                        table: configuration,
                        alignment: table.alignments[column],
                    ))
                    StackedCell(
                        inlines: inlines,
                        header: row > 0 ? table.rows[0][column] : nil,
                        appearance: cellAppearance,
                        alignment: table.alignments[column],
                        lineAbove: appearance.separator(aboveRow: row),
                        lineInFront: column > 0 ? appearance.columnSeparator : nil,
                    )
                    .layoutValue(key: StackedTableLayout.LongestWord.self, value: inlines.renderedText.shareOfLongestWord)
                    .layoutValue(
                        key: StackedTableLayout.Padding.self,
                        value: cellAppearance.padding.leading + cellAppearance.padding.trailing,
                    )
                }
            }
        }
        .padding(appearance.border.space)
        .background(appearance.background ?? .clear)
        .clipShape(shape)
        .overlay {
            if let border = appearance.border {
                shape.strokeBorder(border.color, lineWidth: border.width)
            }
        }
    }
}

private struct StackedCell: View {
    // MARK: - Environment Properties
    @Environment(\.markdownTheme) private var theme
    @Environment(\.font) private var font

    // MARK: - Public Properties
    let inlines: [MarkdownInline]
    /// The title of the column, or `nil` for the title itself.
    let header: [MarkdownInline]?
    let appearance: MarkdownTableCellAppearance
    let alignment: MarkdownTable.Alignment?
    let lineAbove: MarkdownStroke?
    let lineInFront: MarkdownStroke?

    // MARK: - Subviews
    var body: some View {
        let font = appearance.font ?? font ?? .body
        let (textAlignment, horizontal): (TextAlignment, HorizontalAlignment) =
            switch appearance.alignment ?? alignment {
            case .center: (.center, .center)
            case .trailing: (.trailing, .trailing)
            case .leading, nil: (.leading, .leading)
            }
        let vertical: VerticalAlignment =
            switch appearance.verticalAlignment {
            case .top: .top
            case .center: .center
            case .bottom: .bottom
            }
        Text(AttributedString(inlines, font: font, theme: theme))
            .font(appearance.fontWeight.map { font.weight($0) } ?? font)
            .foregroundStyle(appearance.foreground.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.foreground))
            .multilineTextAlignment(textAlignment)
            .padding(appearance.padding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: horizontal, vertical: vertical))
            .background(appearance.background ?? .clear)
            // The lines have their own space. They are often translucent, so there would be a darker spot where they cross.
            .padding(.leading, lineInFront.space)
            .background(alignment: .leading) {
                if let lineInFront {
                    Rectangle().fill(lineInFront.color).frame(width: lineInFront.width)
                }
            }
            .padding(.top, lineAbove.space)
            .background(alignment: .top) {
                if let lineAbove {
                    Rectangle().fill(lineAbove.color).frame(height: lineAbove.width)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel { cell in
                if let header {
                    Text(AttributedString(header, font: font, theme: theme))
                }
                cell
            }
    }
}

/// Finds the widths of the columns in the same way as on the other platforms. `Grid` would make all of them equally wide.
struct StackedTableLayout: Layout {
    /// See ``Swift/String/shareOfLongestWord``.
    struct LongestWord: LayoutValueKey {
        static let defaultValue: CGFloat = 1
    }

    /// The space next to the text of a cell.
    struct Padding: LayoutValueKey {
        static let defaultValue: CGFloat = 0
    }

    /// Measuring is slow, and SwiftUI asks several times for the same size.
    struct Cache {
        let columns: [TableColumn]
        var widths: [CGFloat] = []
        var heights: [CGFloat] = []
    }

    // MARK: - Public Properties
    let columnCount: Int
    let maximumColumnWidth: CGFloat?

    // MARK: - Methods
    func makeCache(subviews: Subviews) -> Cache {
        let columns = (0 ..< columnCount).map { column in
            stride(from: column, to: subviews.count, by: columnCount).reduce(
                into: TableColumn(natural: 0, minimum: 0, smallest: 0),
            ) { result, index in
                let width = subviews[index].sizeThatFits(.unspecified).width.rounded(.up)
                let padding = subviews[index][Padding.self]
                result.natural = max(result.natural, width)
                result.minimum = max(result.minimum, padding + (width - padding) * subviews[index][LongestWord.self])
                result.smallest = max(result.smallest, padding)
            }
        }
        return Cache(columns: columns)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let widths = maximumColumnWidth.map { cache.columns.widths(fitting: 0, limit: $0) }
            ?? cache.columns.widths(fitting: proposal.width ?? .infinity, limit: nil)
        if widths != cache.widths {
            cache.widths = widths
            cache.heights = stride(from: 0, to: subviews.count, by: columnCount).map { row in
                zip(widths, subviews[row ..< row + columnCount]).map { width, cell in
                    cell.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
                }.max()?.rounded(.up) ?? 0
            }
        }
        return CGSize(width: widths.reduce(0, +), height: cache.heights.reduce(0, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        _ = sizeThatFits(proposal: proposal, subviews: subviews, cache: &cache)
        var origin = bounds.origin
        for (index, cell) in subviews.enumerated() {
            let (row, column) = index.quotientAndRemainder(dividingBy: columnCount)
            let size = CGSize(width: cache.widths[column], height: cache.heights[row])
            cell.place(at: origin, proposal: ProposedViewSize(size))
            origin.x += size.width
            if column == columnCount - 1 { origin = CGPoint(x: bounds.minX, y: origin.y + size.height) }
        }
    }
}

extension String {
    /// The approximate width of the longest word in relation to the longest line. SwiftUI has no way to measure it.
    var shareOfLongestWord: CGFloat {
        func longest(_ parts: [Substring]) -> CGFloat { CGFloat(parts.map(\.count).max() ?? 0) }
        let word = longest(split(whereSeparator: \.isWhitespace))
        let line = longest(split(whereSeparator: \.isNewline))
        // A word can consist of wider letters than the rest of the line.
        return line > 0 ? min(1, 1.2 * word / line) : 1
    }
}
#endif
