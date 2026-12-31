import SwiftUI

/// The default style: a rounded border, lines between rows and a tinted header.
public struct AutomaticMarkdownTableStyle: MarkdownTableStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, cornerRadius: 10, rowSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.isHeader ? .markdownFill : nil,
            fontWeight: configuration.isHeader ? .semibold : nil,
        )
    }
}

/// Draws lines around every cell.
public struct GridMarkdownTableStyle: MarkdownTableStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, rowSeparator: .separator, columnSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(fontWeight: configuration.isHeader ? .semibold : nil)
    }
}

/// Tints every other row, and only draws a line below the header.
public struct StripedMarkdownTableStyle: MarkdownTableStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(cornerRadius: 10, headerSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.row.isMultiple(of: 2) && !configuration.isHeader ? .markdownFill : nil,
            fontWeight: configuration.isHeader ? .semibold : nil,
        )
    }
}

/// Aligns the cells without any decoration. The text of the first column starts where the paragraphs around the table start.
public struct PlainMarkdownTableStyle: MarkdownTableStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance()
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        var padding = MarkdownTableCellAppearance.defaultPadding
        if configuration.column == 0 { padding.leading = 0 }
        if configuration.column == configuration.table.columnCount - 1 { padding.trailing = 0 }
        return MarkdownTableCellAppearance(fontWeight: configuration.isHeader ? .semibold : nil, padding: padding)
    }
}

extension MarkdownTableStyle where Self == AutomaticMarkdownTableStyle {
    /// A rounded border, lines between the rows and a tinted header. This is the default.
    public static var automatic: Self { Self() }
}

extension MarkdownTableStyle where Self == GridMarkdownTableStyle {
    /// Lines around every cell.
    public static var grid: Self { Self() }
}

extension MarkdownTableStyle where Self == StripedMarkdownTableStyle {
    /// A tint on every other row, and a line below the header.
    public static var striped: Self { Self() }
}

extension MarkdownTableStyle where Self == PlainMarkdownTableStyle {
    /// No decoration at all. The text of the first column starts where the paragraphs around the table start.
    public static var plain: Self { Self() }
}
