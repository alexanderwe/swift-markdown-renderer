#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import UIKit

/// Describes a table, so that VoiceOver announces the rows, the columns and the headers.
///
/// The cells are created when somebody asks for them, because a table can have thousands.
final class UIKitTableElement: UIAccessibilityElement {
    // MARK: - Public Properties
    private(set) var table: AccessibleTable

    override var accessibilityFrame: CGRect {
        get { textView?.screenFrame(ofUnitsIn: table.textRange) ?? .zero }
        set {}
    }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private var cells: [AccessibleTable.Position: UIKitCellElement] = [:]

    // MARK: - Initializers
    init(_ table: AccessibleTable, isQuoteStart: Bool, textView: MarkdownTextView) {
        self.table = table
        self.textView = textView
        super.init(accessibilityContainer: textView)
        isAccessibilityElement = false
        accessibilityContainerType = .dataTable
        updateLabel(isQuoteStart: isQuoteStart)
    }

    // MARK: - Methods
    /// Shows another version of the same table, for example with more rows. Cells that are still there keep their element.
    func show(_ table: AccessibleTable, isQuoteStart: Bool) {
        updateLabel(isQuoteStart: isQuoteStart)
        guard table != self.table else { return }
        self.table = table
        cells = cells.filter { position, element in
            guard let segment = table.cell(at: position) else { return false }
            element.show(segment)
            return true
        }
    }

    /// The table can be the first thing in a list item or a quote.
    private func updateLabel(isQuoteStart: Bool) {
        let label = table.first.accessibilityPrefix(isQuoteStart: isQuoteStart).trimmingCharacters(in: .whitespaces)
        accessibilityLabel = label.isEmpty ? nil : label
        accessibilityValue = table.first.accessibilityItem.marker?.checkboxValue
    }

    func cell(at position: AccessibleTable.Position) -> UIKitCellElement? {
        if let cell = cells[position] { return cell }
        guard let segment = table.cell(at: position) else { return nil }
        let cell = UIKitCellElement(segment, position: position, table: self, textView: textView)
        cells[position] = cell
        return cell
    }

    // MARK: Container
    override func accessibilityElementCount() -> Int {
        table.rowCount * table.columnCount
    }

    override func accessibilityElement(at index: Int) -> Any? {
        guard (0 ..< accessibilityElementCount()).contains(index) else { return nil }
        return cell(at: AccessibleTable.Position(row: index / table.columnCount, column: index % table.columnCount))
    }

    override func index(ofAccessibilityElement element: Any) -> Int {
        guard let position = (element as? UIKitCellElement)?.position else { return NSNotFound }
        return position.row * table.columnCount + position.column
    }
}

extension UIKitTableElement: UIAccessibilityContainerDataTable {
    func accessibilityRowCount() -> Int { table.rowCount }
    func accessibilityColumnCount() -> Int { table.columnCount }

    func accessibilityDataTableCellElement(forRow row: Int, column: Int) -> (any UIAccessibilityContainerDataTableCell)? {
        cell(at: AccessibleTable.Position(row: row, column: column))
    }

    func accessibilityHeaderElements(forColumn column: Int) -> [any UIAccessibilityContainerDataTableCell]? {
        cell(at: AccessibleTable.Position(row: 0, column: column)).map { [$0] }
    }
}

/// Describes a cell of a table. If it contains a link, activating it opens the link.
final class UIKitCellElement: UIAccessibilityElement {
    // MARK: - Public Properties
    let position: AccessibleTable.Position

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            // One link can be opened with a double tap, but more of them need names.
            var actions = links.count < 2 ? [] : links.map { link in
                UIAccessibilityCustomAction(name: link.label.string) { [weak self] _ in self?.open(link) ?? false }
            }
            #if !os(tvOS)
            actions += textView?.itemAccessibilityActions(in: links.count == 1 ? links[0].range : segment.textRange) ?? []
            actions += textView?.menuAccessibilityActions(for: segment.textRange) ?? []
            #endif
            return actions
        }
        set {}
    }

    override var accessibilityFrame: CGRect {
        get { textView?.screenFrame(ofCellAt: segment.textRange.location) ?? .zero }
        set {}
    }

    // MARK: - Private Properties
    private weak var textView: MarkdownTextView?
    private var segment: MarkdownSegment
    private var links: [AccessibilityText] = []

    // MARK: - Initializers
    fileprivate init(
        _ segment: MarkdownSegment,
        position: AccessibleTable.Position,
        table: UIKitTableElement,
        textView: MarkdownTextView?,
    ) {
        self.segment = segment
        self.position = position
        self.textView = textView
        super.init(accessibilityContainer: table)
        update()
    }

    // MARK: - Methods
    fileprivate func show(_ segment: MarkdownSegment) {
        guard segment != self.segment else { return }
        self.segment = segment
        update()
    }

    private func update() {
        let label = segment.accessibilityItem.label
        // Without a label, VoiceOver would stop at the cell without saying anything.
        accessibilityLabel = label.isEmpty ? String(localized: "Empty", bundle: .module) : label
        links = segment.accessibilityTexts(isQuoteStart: false).filter { $0.link != nil }
        accessibilityTraits = links.isEmpty ? .staticText : .link
        if position.row == 0 { accessibilityTraits.insert(.header) }
    }

    override func accessibilityActivate() -> Bool {
        links.first.map(open) ?? false
    }

    private func open(_ text: AccessibilityText) -> Bool {
        guard let link = text.link, let textView else { return false }
        textView.activate(UnitLink(destination: link, range: text.range))
        return true
    }
}

extension UIKitCellElement: UIAccessibilityContainerDataTableCell {
    func accessibilityRowRange() -> NSRange { NSRange(location: position.row, length: 1) }
    func accessibilityColumnRange() -> NSRange { NSRange(location: position.column, length: 1) }
}

extension MarkdownTextView {
    fileprivate func screenFrame(ofUnitsIn range: NSRange) -> CGRect {
        let layout = controller.layout
        guard let first = layout.unitIndex(forTextOffset: range.location),
              let last = layout.unitIndex(forTextOffset: NSMaxRange(range))
        else { return .zero }
        return UIAccessibility.convertToScreenCoordinates(layout.units[first].frame.union(layout.units[last].frame), in: self)
    }

    /// The visible area of a cell on the screen. Without a layout, only the area of the rows around it is known.
    fileprivate func screenFrame(ofCellAt offset: Int) -> CGRect {
        let layout = controller.layout
        guard let index = layout.unitIndex(forTextOffset: offset) else { return .zero }
        let unit = layout.units[index]
        let cell = layout.tableCell(at: offset)?.frame ?? unit.frame
        let visible = cell.intersection(unit.visibleFrame)
        return UIAccessibility.convertToScreenCoordinates(visible.isNull ? cell : visible, in: self)
    }
}
#endif
