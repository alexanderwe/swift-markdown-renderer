#if !os(watchOS)
import Foundation
import MarkdownCore

extension TextComposer {
    /// Shows a table as text with tabs between the cells.
    ///
    /// This is a stand-in until tables have their own ``UnitContent``. Then ``LayoutEngine/makeContent(for:style:attachments:)``
    /// creates that one instead, and ``HeightEstimator`` needs an estimate for it.
    func table(_ table: MarkdownTable) -> ComposedText {
        compose(TextTraits(), color: baseColor) { builder in
            for (rowIndex, row) in ([table.header] + table.rows).enumerated() {
                if rowIndex > 0 {
                    builder.append("\n")
                }
                for (columnIndex, cell) in row.enumerated() {
                    if columnIndex > 0 {
                        builder.append("\t")
                    }
                    builder.append(rowIndex == 0 ? [.strong(cell)] : cell)
                }
            }
        }
    }
}
#endif
