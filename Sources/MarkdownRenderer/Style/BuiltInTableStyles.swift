import SwiftUI

/// The default style: a rounded border, lines between rows and a tinted header.
public struct AutomaticMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

    public func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
        MarkdownTableAppearance(border: .separator, cornerRadius: 10, rowSeparator: .separator)
    }

    public func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
        MarkdownTableCellAppearance(
            background: configuration.isHeader ? .tableFill : nil,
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
            background: configuration.row.isMultiple(of: 2) && !configuration.isHeader ? .tableFill : nil,
            fontWeight: configuration.isHeader ? .semibold : nil,
        )
    }
}

/// Aligns the cells without any decoration. The text of the first column starts where the paragraphs around the table start.
public struct PlainMarkdownTableStyle: MarkdownTableStyle {
    public init() {}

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

extension Color {
    /// Sets rows apart in light and dark appearances, and more clearly with increased contrast.
    fileprivate static var tableFill: Color {
        #if os(iOS) || os(visionOS)
        Color(uiColor: .tertiarySystemFill)
        #else
        Color.secondary.opacity(0.15)
        #endif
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
