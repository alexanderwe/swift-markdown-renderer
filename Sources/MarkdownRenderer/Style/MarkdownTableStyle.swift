public import SwiftUI

/// Defines how tables look.
///
/// A style describes the appearance of a table and its cells with values instead of views. The table is therefore still
/// drawn natively: its text takes part in the selection of the document and assistive technologies see a real table.
///
/// ```swift
/// struct InvoiceTableStyle: MarkdownTableStyle {
///     func tableAppearance(configuration: TableConfiguration) -> MarkdownTableAppearance {
///         .init(border: .separator, cornerRadius: 12, rowSeparator: .separator)
///     }
///
///     func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
///         .init(background: configuration.isHeader ? .blue.opacity(0.15) : nil)
///     }
/// }
/// ```
///
/// Styles are evaluated on background threads and are part of the layout cache key, hence `Sendable` and `Hashable`.
/// Structures get the `Hashable` conformance for free if all their properties are hashable.
public protocol MarkdownTableStyle: Sendable, Hashable {
    typealias TableConfiguration = MarkdownTableConfiguration
    typealias CellConfiguration = MarkdownTableCellConfiguration

    /// Returns the background, the border and the lines of a table.
    func tableAppearance(configuration: TableConfiguration) -> MarkdownTableAppearance
    /// Returns how a single cell looks.
    func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance
}

/// The properties of a table a style can base its decisions on.
public struct MarkdownTableConfiguration: Sendable, Hashable {
    /// The number of rows including the header.
    public let rowCount: Int
    public let columnCount: Int
}

/// The properties of a cell a style can base its decisions on.
public struct MarkdownTableCellConfiguration: Sendable, Hashable {
    /// The index of the row. The header is row 0.
    public let row: Int
    public let column: Int
    public let table: MarkdownTableConfiguration

    /// The alignment given in the Markdown source, if any.
    public let alignment: MarkdownTable.Alignment?

    public var isHeader: Bool { row == 0 }
}

/// The appearance of a table as a whole.
public struct MarkdownTableAppearance: Sendable, Hashable {
    // MARK: - Public Properties
    public var background: Color?
    public var border: MarkdownStroke?
    public var cornerRadius: CGFloat
    public var rowSeparator: MarkdownStroke?
    public var columnSeparator: MarkdownStroke?

    /// The line between the header and the body, or `nil` to use ``rowSeparator``.
    public var headerSeparator: MarkdownStroke?

    // MARK: - Initializers
    public init(
        background: Color? = nil,
        border: MarkdownStroke? = nil,
        cornerRadius: CGFloat = 0,
        rowSeparator: MarkdownStroke? = nil,
        columnSeparator: MarkdownStroke? = nil,
        headerSeparator: MarkdownStroke? = nil,
    ) {
        self.background = background
        self.border = border
        self.cornerRadius = cornerRadius
        self.rowSeparator = rowSeparator
        self.columnSeparator = columnSeparator
        self.headerSeparator = headerSeparator
    }
}

extension MarkdownTableAppearance {
    /// The line above a row. The header is row 0.
    func separator(aboveRow row: Int) -> MarkdownStroke? {
        switch row {
        case 0: nil
        case 1: headerSeparator ?? rowSeparator
        default: rowSeparator
        }
    }
}

extension MarkdownStroke? {
    /// The space a line takes between two cells. Whole numbers keep the text on pixel boundaries.
    var space: CGFloat { self.map { max(0, $0.width).rounded(.up) } ?? 0 }
}

/// The appearance of a single cell.
public struct MarkdownTableCellAppearance: Sendable, Hashable {
    /// The position of the text in a cell that is higher than its text.
    public enum VerticalAlignment: Sendable, Hashable {
        case top
        case center
        case bottom
    }

    // MARK: - Public Properties
    public static let defaultPadding = EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)

    public var background: Color?

    /// The text color, or `nil` to use the color of the theme.
    public var textColor: Color?

    /// The font, or `nil` to use the font of the document.
    public var font: Font?
    public var fontWeight: Font.Weight?
    public var padding: EdgeInsets

    /// The text alignment, or `nil` to use the alignment given in the Markdown source.
    public var alignment: MarkdownTable.Alignment?
    public var verticalAlignment: VerticalAlignment

    // MARK: - Initializers
    public init(
        background: Color? = nil,
        textColor: Color? = nil,
        font: Font? = nil,
        fontWeight: Font.Weight? = nil,
        padding: EdgeInsets = Self.defaultPadding,
        alignment: MarkdownTable.Alignment? = nil,
        verticalAlignment: VerticalAlignment = .top,
    ) {
        self.background = background
        self.textColor = textColor
        self.font = font
        self.fontWeight = fontWeight
        self.padding = padding
        self.alignment = alignment
        self.verticalAlignment = verticalAlignment
    }

    // MARK: - Methods
    public func hash(into hasher: inout Hasher) {
        hasher.combine(background)
        hasher.combine(textColor)
        hasher.combine(font)
        hasher.combine(fontWeight)
        hasher.combine(padding)
        hasher.combine(alignment)
        hasher.combine(verticalAlignment)
    }
}

/// Defines what happens if a table is wider than the available space.
public enum MarkdownTableLayout: Sendable, Hashable {
    /// The table keeps the given width and its content scrolls horizontally.
    case scrolls
    /// The table is as wide as its content and extends beyond the bounds of the view.
    case overflows
    /// The columns shrink and their text wraps, so the table always fits.
    case wraps
}
