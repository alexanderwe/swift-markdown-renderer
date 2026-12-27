#if os(watchOS) || DEBUG
import MarkdownCore
import SwiftUI

/// Shows a table as a grid. It scrolls horizontally if it is too wide, unless the ``MarkdownTableLayout`` says otherwise.
struct StackedTable: View {
    let chunk: MarkdownSegment.TableChunk

    private var table: MarkdownTable {
        MarkdownTable(alignments: chunk.alignments, header: chunk.rows.first ?? [], rows: Array(chunk.rows.dropFirst()))
    }

    @Environment(\.markdownTableStyle) private var style
    @Environment(\.markdownTableLayout) private var layout

    var body: some View {
        ViewThatFits(in: .horizontal) {
            StackedGrid(table: table, style: style)
            switch layout {
            case .scrolls:
                ScrollView(.horizontal) {
                    StackedGrid(table: table, style: style, maximumCellWidth: 160)
                }
            case .overflows:
                StackedGrid(table: table, style: style, maximumCellWidth: 160)
                    .fixedSize()
                    .frame(maxWidth: .infinity, alignment: .leading)
            case .wraps:
                StackedGrid(table: table, style: style)
            }
        }
    }
}

private struct StackedGrid: View {
    let table: MarkdownTable
    let style: any MarkdownTableStyle
    var maximumCellWidth: CGFloat?

    var body: some View {
        let configuration = MarkdownTableConfiguration(rowCount: table.rows.count + 1, columnCount: table.alignments.count)
        let appearance = style.tableAppearance(configuration: configuration)
        let shape = RoundedRectangle(cornerRadius: appearance.cornerRadius)
        Grid(horizontalSpacing: 0, verticalSpacing: 0) {
            // The rows never change their order, so their position identifies them.
            ForEach(Array(([table.header] + table.rows).enumerated()), id: \.offset) { row, cells in
                GridRow {
                    ForEach(Array(cells.enumerated()), id: \.offset) { column, inlines in
                        StackedCell(
                            inlines: inlines,
                            header: row > 0 ? table.header[column] : nil,
                            appearance: style.cellAppearance(configuration: MarkdownTableCellConfiguration(
                                row: row,
                                column: column,
                                table: configuration,
                                alignment: table.alignments[column],
                            )),
                            alignment: table.alignments[column],
                            maximumWidth: maximumCellWidth,
                        )
                        .overlay(alignment: .top) {
                            let separator = row == 1 ? appearance.headerSeparator ?? appearance.rowSeparator : appearance
                                .rowSeparator
                            if row > 0, let separator {
                                Rectangle().fill(separator.color).frame(height: separator.width)
                            }
                        }
                        .overlay(alignment: .leading) {
                            if column > 0, let separator = appearance.columnSeparator {
                                Rectangle().fill(separator.color).frame(width: separator.width)
                            }
                        }
                    }
                }
            }
        }
        // The cells fill their row, but the rows must not fill the height of the screen.
        .fixedSize(horizontal: false, vertical: true)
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
    let inlines: [MarkdownInline]
    /// The title of the column, or `nil` for the title itself.
    let header: [MarkdownInline]?
    let appearance: MarkdownTableCellAppearance
    let alignment: MarkdownTable.Alignment?
    let maximumWidth: CGFloat?

    @Environment(\.markdownTheme) private var theme
    @Environment(\.font) private var font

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
        MaximumWidth(maximumWidth ?? .infinity) {
            Text(AttributedString(inlines, font: font, theme: theme))
                .font(appearance.fontWeight.map { font.weight($0) } ?? font)
                .foregroundStyle(appearance.foreground.map { AnyShapeStyle($0) } ?? AnyShapeStyle(.foreground))
                .multilineTextAlignment(textAlignment)
        }
        .padding(appearance.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(horizontal: horizontal, vertical: vertical))
        .background(appearance.background ?? .clear)
        .accessibilityElement(children: .combine)
        .accessibilityLabel { cell in
            if let header {
                Text(AttributedString(header, font: font, theme: theme))
            }
            cell
        }
    }
}

/// Wraps a text that would be wider. `frame(maxWidth:)` does not, if there is no limit from outside.
private struct MaximumWidth: Layout {
    let maximum: CGFloat

    init(_ maximum: CGFloat) {
        self.maximum = maximum
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        subviews.first?.sizeThatFits(limited(proposal)) ?? .zero
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: limited(proposal))
    }

    private func limited(_ proposal: ProposedViewSize) -> ProposedViewSize {
        guard maximum < .infinity else { return proposal }
        return ProposedViewSize(width: min(proposal.width ?? maximum, maximum), height: proposal.height)
    }
}
#endif
