import SwiftUI

/// The default style: a rounded border, lines between rows and a tinted header.
public struct AutomaticMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, cornerRadius: 10, rowSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.isHeader ? Color.secondary.opacity(0.1) : nil,
            fontWeight: configuration.isHeader ? .semibold : nil,
        )
    }
}

/// Draws lines around every cell.
public struct GridMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, rowSeparator: .separator, columnSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(fontWeight: configuration.isHeader ? .semibold : nil)
    }
}

/// Tints every other row instead of drawing lines.
public struct StripedMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(cornerRadius: 10, headerSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.row.isMultiple(of: 2) && !configuration.isHeader ? Color.secondary.opacity(0.1) : nil,
            fontWeight: configuration.isHeader ? .semibold : nil,
        )
    }
}

/// Aligns the cells without any decoration.
public struct PlainMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance()
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(fontWeight: configuration.isHeader ? .semibold : nil)
    }
}

extension MarkdownTableStyle where Self == AutomaticMarkdownTableStyle {
    public static var automatic: Self { Self() }
}

extension MarkdownTableStyle where Self == GridMarkdownTableStyle {
    public static var grid: Self { Self() }
}

extension MarkdownTableStyle where Self == StripedMarkdownTableStyle {
    public static var striped: Self { Self() }
}

extension MarkdownTableStyle where Self == PlainMarkdownTableStyle {
    public static var plain: Self { Self() }
}
