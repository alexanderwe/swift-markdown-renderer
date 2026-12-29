#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore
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
            foreground: configuration.isHeader ? .white : isTotal ? accent : nil,
            font: configuration.column == 0 || configuration.isHeader ? nil : .callout,
            fontWeight: configuration.isHeader || isTotal ? .bold : nil,
            padding: EdgeInsets(top: 6, leading: padding, bottom: 6, trailing: padding),
            alignment: configuration.column == configuration.table.columnCount - 1 ? .trailing : nil,
            verticalAlignment: .center,
        )
    }
}

enum TestTables {
    // MARK: - Public Properties
    static let small = """
    | Planet | Moons | Discovered |
    |:-------|------:|:----------:|
    | Mars | 2 | 1877 |
    | Jupiter | 97 | 1610 |
    | Saturn | 274 | 1655 |
    """

    static let formatted = """
    | Syntax | Result | Notes |
    |--------|--------|-------|
    | `**text**` | **text** | Strong [link](https://example.com/strong) |
    | `*text*` | *text* | |
    | | ~~gone~~ | Footnote-like and `code` in a longer sentence that has to wrap |
    | `$x$` | $x^2 + 1$ | ![A cat](cat.png) |
    """

    static let wide = """
    | Name | Department | Location | Start date | Phone number | Notes |
    |:-----|:-----------|:---------|:----------:|-------------:|:------|
    | Robin Example | Research and Development | Hamburg | 2019-04-01 | +49 40 555 0100 | Works on Mondays, Tuesdays and \
    every other Friday, and answers messages on the days in between |
    | Kim Sample | Customer Support | Copenhagen | 2021-11-15 | +45 55 50 10 20 | None |
    | Sasha Placeholder | Finance | Vienna | 2016-02-01 | +43 1 555 0130 | Only by phone |
    """

    static let rightToLeft = """
    | الكوكب | الأقمار | الاكتشاف |
    |:-------|------:|:----------:|
    | المريخ | 2 | 1877 |
    | المشتري وهو أكبر الكواكب | 97 | 1610 |
    """

    // MARK: - Methods
    static func generated(rows: Int, columns: Int = 5) -> String {
        let words = ["Alpha", "Beta release", "Gamma", "Delta and more", "Epsilon", "Zeta"]
        let header = "| " + (0 ..< columns).map { "Column \($0)" }.joined(separator: " | ") + " |"
        let line = "|" + String(repeating: "---|", count: columns)
        let body = (0 ..< rows).map { row in
            "| " + (0 ..< columns).map { "\(words[(row + $0) % words.count]) \(row)" }.joined(separator: " | ") + " |"
        }
        return ([header, line] + body).joined(separator: "\n")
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
#endif
