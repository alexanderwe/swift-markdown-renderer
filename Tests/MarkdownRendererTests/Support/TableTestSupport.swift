#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// A style as an app could define it, with everything the built-in ones do not use.
struct InvoiceTableStyle: MarkdownTableStyle {
    // MARK: - Public Properties
    var accent = Color.orange
    var padding: CGFloat = 14

    // MARK: - Methods
    func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(
            background: accent.opacity(0.05),
            border: MarkdownStroke(color: accent, width: 2),
            cornerRadius: 14,
            columnSeparator: MarkdownStroke(color: accent.opacity(0.4)),
            headerSeparator: MarkdownStroke(color: accent, width: 2),
        )
    }

    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        let isTotal = configuration.row == configuration.table.rowCount - 1
        return MarkdownTableCellAppearance(
            background: configuration.isHeader ? accent : isTotal ? accent.opacity(0.25) : nil,
            textColor: configuration.isHeader ? .white : isTotal ? accent : nil,
            font: configuration.column == 0 || configuration.isHeader ? nil : .callout,
            fontWeight: configuration.isHeader || isTotal ? .bold : nil,
            padding: EdgeInsets(top: 6, leading: padding, bottom: 6, trailing: padding),
            alignment: configuration.column == configuration.table.columnCount - 1 ? .trailing : nil,
            verticalAlignment: .center,
        )
    }
}

extension RenderStyle {
    init(table: some MarkdownTableStyle, layout: MarkdownTableLayout = .scrolls, font: Font? = .system(size: 17)) {
        self.init(font: font)
        tableStyle = table
        tableLayout = layout
    }
}

extension DocumentLayout {
    var tables: [TableUnitContent] { units.compactMap { $0.content as? TableUnitContent } }
}

extension EdgeInsets {
    /// The same distance on all sides.
    init(_ distance: CGFloat) {
        self.init(top: distance, leading: distance, bottom: distance, trailing: distance)
    }
}
#endif
