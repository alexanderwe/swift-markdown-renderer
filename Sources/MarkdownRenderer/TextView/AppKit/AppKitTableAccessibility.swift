#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore

/// Describes a table with its rows, columns and cells, in the same way as WebKit does.
///
/// The parts are created when an assistive technology asks for them, because a table can have thousands of cells.
final class TableAccessibilityElement: TextAccessibilityElement, BlockAccessibilityElement {
    // MARK: - Public Properties
    private(set) var table: AccessibleTable

    var textRange: NSRange { table.textRange }

    var links: [LinkAccessibilityElement] {
        table.positionsOfLinks.compactMap { cell(at: $0)?.text.links }.flatMap(\.self)
    }

    // MARK: - Private Properties
    private var rows: [Int: TableRowAccessibilityElement] = [:]
    private var columns: [Int: TableColumnAccessibilityElement] = [:]
    private var cells: [AccessibleTable.Position: TableCellAccessibilityElement] = [:]

    // MARK: - Initializers
    init(_ table: AccessibleTable, isQuoteStart: Bool, view: MarkdownTextView) {
        self.table = table
        super.init()
        self.view = view
        setAccessibilityParent(view)
        setAccessibilityRole(.table)
        updateLabel(isQuoteStart: isQuoteStart)
    }

    // MARK: - Methods
    /// Shows another version of the same table, for example with more rows. Cells that are still there keep their element.
    func show(_ table: AccessibleTable, isQuoteStart: Bool) {
        updateLabel(isQuoteStart: isQuoteStart)
        guard table != self.table else { return }
        self.table = table
        rows = rows.filter { $0.key < table.rowCount }
        columns = columns.filter { $0.key < table.columnCount }
        cells = cells.filter { position, element in
            guard let segment = table.cell(at: position) else { return false }
            element.text.show(segment, isQuoteStart: false)
            return true
        }
    }

    /// The table can be the first thing in a list item or a quote.
    private func updateLabel(isQuoteStart: Bool) {
        let label = SpokenText(table.first, isQuoteStart: isQuoteStart).string
        setAccessibilityLabel(label.isEmpty ? nil : label)
    }

    func text(at offset: Int) -> UnitAccessibilityElement? {
        table.position(at: offset).flatMap { cell(at: $0)?.text }
    }

    override func accessibilityFrame() -> NSRect {
        let (view, range) = (view, textRange)
        return MainActor.assumeIsolated { view?.screenFrame(ofUnitsIn: range) ?? .zero }
    }

    // MARK: Parts
    func cell(at position: AccessibleTable.Position) -> TableCellAccessibilityElement? {
        if let cell = cells[position] { return cell }
        guard let view, let segment = table.cell(at: position) else { return nil }
        let cell = TableCellAccessibilityElement(segment, position: position, row: row(position.row), table: self, view: view)
        cells[position] = cell
        return cell
    }

    private func row(_ index: Int) -> TableRowAccessibilityElement {
        let row = rows[index] ?? TableRowAccessibilityElement(index, table: self)
        rows[index] = row
        return row
    }

    private func column(_ index: Int) -> TableColumnAccessibilityElement {
        let column = columns[index] ?? TableColumnAccessibilityElement(index, table: self)
        columns[index] = column
        return column
    }

    override func accessibilityRows() -> [Any]? { (0 ..< table.rowCount).map(row) }
    override func accessibilityColumns() -> [Any]? { (0 ..< table.columnCount).map(column) }
    override func accessibilityChildren() -> [Any]? { (accessibilityRows() ?? []) + (accessibilityColumns() ?? []) }
    override func accessibilityRowCount() -> Int { table.rowCount }
    override func accessibilityColumnCount() -> Int { table.columnCount }

    override func accessibilityCell(forColumn column: Int, row: Int) -> Any? {
        cell(at: AccessibleTable.Position(row: row, column: column))
    }

    override func accessibilityColumnHeaderUIElements() -> [Any]? {
        (0 ..< table.columnCount).compactMap { cell(at: AccessibleTable.Position(row: 0, column: $0)) }
    }
}

final class TableRowAccessibilityElement: TextAccessibilityElement {
    // MARK: - Public Properties
    var cells: [TableCellAccessibilityElement] {
        guard let table else { return [] }
        return (0 ..< table.table.columnCount).compactMap { table.cell(at: AccessibleTable.Position(row: index, column: $0)) }
    }

    // MARK: - Private Properties
    private weak var table: TableAccessibilityElement?
    private let index: Int

    // MARK: - Initializers
    fileprivate init(_ index: Int, table: TableAccessibilityElement) {
        self.index = index
        self.table = table
        super.init()
        setAccessibilityParent(table)
        setAccessibilityRole(.row)
        setAccessibilityIndex(index)
    }

    // MARK: - Methods
    override func accessibilityChildren() -> [Any]? { cells }

    override func accessibilityFrame() -> NSRect {
        cells.reduce(.null) { $0.union($1.accessibilityFrame()) }
    }
}

final class TableColumnAccessibilityElement: TextAccessibilityElement {
    // MARK: - Private Properties
    private weak var table: TableAccessibilityElement?
    private let index: Int

    private var header: TableCellAccessibilityElement? {
        table?.cell(at: AccessibleTable.Position(row: 0, column: index))
    }

    // MARK: - Initializers
    fileprivate init(_ index: Int, table: TableAccessibilityElement) {
        self.index = index
        self.table = table
        super.init()
        setAccessibilityParent(table)
        setAccessibilityRole(.column)
        setAccessibilityIndex(index)
    }

    // MARK: - Methods
    override func accessibilityHeader() -> Any? { header }

    override func accessibilityChildren() -> [Any]? {
        guard let table else { return [] }
        return (0 ..< table.table.rowCount).compactMap { table.cell(at: AccessibleTable.Position(row: $0, column: index)) }
    }

    override func accessibilityFrame() -> NSRect {
        guard let table, let header = header?.accessibilityFrame() else { return .zero }
        let frame = table.accessibilityFrame()
        return CGRect(x: header.minX, y: frame.minY, width: header.width, height: frame.height)
    }
}

/// A cell of a table. Its text is a child that can be explored like a paragraph.
final class TableCellAccessibilityElement: TextAccessibilityElement {
    // MARK: - Public Properties
    let text: UnitAccessibilityElement

    // MARK: - Private Properties
    private weak var table: TableAccessibilityElement?
    private let position: AccessibleTable.Position

    // MARK: - Initializers
    fileprivate init(
        _ segment: MarkdownSegment,
        position: AccessibleTable.Position,
        row: TableRowAccessibilityElement,
        table: TableAccessibilityElement,
        view: MarkdownTextView,
    ) {
        self.position = position
        self.table = table
        self.text = UnitAccessibilityElement(segment, isQuoteStart: false, view: view)
        super.init()
        self.view = view
        text.setAccessibilityParent(self)
        setAccessibilityParent(row)
        setAccessibilityRole(.cell)
        setAccessibilityRowIndexRange(NSRange(location: position.row, length: 1))
        setAccessibilityColumnIndexRange(NSRange(location: position.column, length: 1))
    }

    // MARK: - Methods
    override func accessibilityChildren() -> [Any]? {
        text.spokenText.string.isEmpty ? [] : [text]
    }

    override func accessibilityColumnHeaderUIElements() -> [Any]? {
        guard position.row > 0 else { return nil }
        return table?.cell(at: AccessibleTable.Position(row: 0, column: position.column)).map { [$0] }
    }

    override func accessibilityFrame() -> NSRect { text.accessibilityFrame() }
}
#endif
