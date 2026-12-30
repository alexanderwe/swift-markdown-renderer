#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitTableTests {
    // MARK: - Private Properties
    private let source = "Before the table\n\n\(TestTables.small)\n\nAfter the table"

    // MARK: - Methods
    private func host(_ source: String, layout: MarkdownTableLayout = .scrolls) -> HostedTextView {
        let host = HostedTextView(source)
        host.textView.tableLayout = layout
        host.window.layoutIfNeeded()
        return host
    }

    private func range(of text: String, in host: HostedTextView) -> NSRange {
        (host.textView.document.text as NSString).range(of: text)
    }

    // MARK: Accessibility
    @Test("VoiceOver finds one table with rows, columns and headers")
    func dataTable() async throws {
        let host = host("Text\n\n\(TestTables.generated(rows: 100))\n\nText")
        #expect(host.textView.accessibilityElementCount() == 3)
        let table = try #require(host.textView.accessibilityElement(at: 1) as? UIKitTableElement)
        #expect(host.textView.index(ofAccessibilityElement: table) == 1)
        #expect(table.accessibilityContainerType == .dataTable && !table.isAccessibilityElement)
        #expect(table.accessibilityRowCount() == 101 && table.accessibilityColumnCount() == 5)
        #expect(table.accessibilityElementCount() == 505)

        let cell = try #require(table.accessibilityDataTableCellElement(forRow: 80, column: 2) as? UIKitCellElement)
        #expect(cell.accessibilityLabel == "Delta and more 79" && cell.accessibilityTraits == .staticText)
        #expect(cell.accessibilityRowRange() == NSRange(location: 80, length: 1))
        #expect(cell.accessibilityColumnRange() == NSRange(location: 2, length: 1))
        #expect(table.accessibilityElement(at: 402) as? UIKitCellElement === cell)
        #expect(table.index(ofAccessibilityElement: cell) == 402 && host.textView.index(ofAccessibilityElement: cell) == 1)
        let header = try #require(table.accessibilityHeaderElements(forColumn: 2)?.first as? UIKitCellElement)
        #expect(header.accessibilityLabel == "Column 2" && header.accessibilityTraits.contains(.header))

        // Until the row is laid out, a cell has the frame of the rows around it.
        let controller = host.textView.controller
        let offset = range(of: "Delta and more 79", in: host).location
        await host.wait { controller.layout.tableCell(at: offset) != nil }
        // With a large font, the column is only visible after scrolling.
        let index = try #require(controller.layout.unitIndex(forTextOffset: offset))
        let content = try #require(controller.layout.wideContent(ofUnitAt: index))
        let laidOut = try #require(controller.layout.tableCell(at: offset))
        controller.scroll(content.id, to: laidOut.frame.minX)
        let frame = cell.accessibilityFrame
        #expect(table.accessibilityFrame.contains(frame) && (10 ..< 100).contains(frame.height) && frame.width > 50)
    }

    @Test("VoiceOver says that a cell is empty")
    func emptyCells() throws {
        let host = host("| | b |\n|---|---|\n| a | |")
        let table = try #require(host.textView.accessibilityElement(at: 0) as? UIKitTableElement)
        let labels = (0 ..< 4).map { (table.accessibilityElement(at: $0) as? UIKitCellElement)?.accessibilityLabel }
        let empty = String(localized: "Empty", bundle: .module)
        #expect(!empty.isEmpty && labels == [empty, "b", "a", empty])
    }

    @Test("Activating a cell opens its link, and several links are actions")
    func linksInCells() throws {
        let links = "[one](https://example.com/1) or [two](https://example.com/2)"
        let host = host("| a | b |\n|---|---|\n| [zero](https://example.com/0) | \(links) |")
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        let table = try #require(host.textView.accessibilityElement(at: 0) as? UIKitTableElement)
        let single = try #require(table.cell(at: AccessibleTable.Position(row: 1, column: 0)))
        #expect(single.accessibilityTraits.contains(.link) && single.accessibilityActivate())
        let several = try #require(table.cell(at: AccessibleTable.Position(row: 1, column: 1)))
        #expect(several.accessibilityLabel == "one or two")
        let actions = try #require(several.accessibilityCustomActions)
        #expect(actions.map(\.name) == ["one", "two"])
        #expect(actions[1].actionHandler?(actions[1]) == true)
        #expect(delegate.urls.map(\.lastPathComponent) == ["0", "2"])
        #expect(table.cell(at: AccessibleTable.Position(row: 0, column: 0))?.accessibilityActivate() == false)
        let frame = try #require(host.textView.controller.layout.tableCell(at: range(of: "zero", in: host).location)?.frame)
        #expect(single.accessibilityFrame == UIAccessibility.convertToScreenCoordinates(frame, in: host.textView))
    }

    @Test("Cells stay the same while rows arrive")
    func cellsStayTheSame() throws {
        let host = host("- \(TestTables.generated(rows: 12).replacing("\n", with: "\n  "))")
        let table = try #require(host.textView.accessibilityElement(at: 0) as? UIKitTableElement)
        #expect(table.accessibilityLabel == "•")
        let cell = try #require(table.cell(at: AccessibleTable.Position(row: 12, column: 0)))
        host.textView.document = MarkdownDocument(parsing: "- \(TestTables.generated(rows: 13).replacing("\n", with: "\n  "))")
        #expect(host.textView.accessibilityElement(at: 0) as? UIKitTableElement === table)
        #expect(table.accessibilityRowCount() == 14 && table.cell(at: AccessibleTable.Position(row: 12, column: 0)) === cell)
    }

    // MARK: Layers
    @Test("The backgrounds of tables lie between the other backgrounds and the highlights")
    func backgroundLayers() throws {
        let host = host(TestTables.generated(rows: 100))
        let renderer = host.textView.renderer
        #expect(renderer.layer.sublayers?.firstIndex(of: renderer.unitBackgrounds.root) == 1)
        #expect((1 ... 5).contains(renderer.unitBackgrounds.layers.count))
        let layer = try #require(renderer.unitBackgrounds.layers.values.first)
        let before = (layer.sublayers?.last as? CAShapeLayer)?.fillColor
        host.window.overrideUserInterfaceStyle = .dark
        host.window.layoutIfNeeded()
        #if !os(visionOS)
        // There is no light appearance on visionOS.
        #expect((layer.sublayers?.last as? CAShapeLayer)?.fillColor != before)
        #endif
    }

    @Test("A table that overflows is drawn beyond the edges and receives touches there")
    func overflowingTables() {
        let host = host(TestTables.generated(rows: 3, columns: 30), layout: .overflows)
        let layers = host.textView.renderer.visibleLayers
        #expect(layers.allSatisfy { $0.frame.width <= 2 * UIKitLayoutRenderer.tileLength })
        #expect((layers.map(\.frame.maxX).max() ?? 0) > 500 && (layers.map(\.frame.minX).max() ?? .infinity) < 1000)
        #if !os(tvOS)
        #expect(host.textView.point(inside: CGPoint(x: 900, y: 40), with: nil))
        #endif
        #expect(!host.textView.point(inside: CGPoint(x: 900, y: 4000), with: nil))
        #expect(host.textView.frame.width == 400)
    }

    @Test("Other colors keep the text of the cells")
    func otherColors() {
        let host = host(source)
        host.textView.tableStyle = InvoiceTableStyle()
        host.window.layoutIfNeeded()
        host.textView.renderer.visibleLayers.forEach { $0.displayIfNeeded() }
        let texts = host.textView.controller.layout.tables.first?.cells.map(\.text)
        host.textView.tableStyle = InvoiceTableStyle(accent: .purple)
        host.window.layoutIfNeeded()
        let other = host.textView.controller.layout.tables.first?.cells.map(\.text)
        #expect(texts?.elementsEqual(other ?? [], by: ===) == true)
    }

    #if !os(tvOS)

    // MARK: Selection
    @Test("The arrow keys move up and down within a column")
    func movingVertically() throws {
        let host = host(source)
        host.textView.prepareForTouches()
        let selection = try #require(host.textView.selectionView)
        var offset = range(of: "Moons", in: host).location
        var rows: [Int] = []
        for _ in 0 ..< 4 {
            let start = UIKitTextPosition(offset)
            offset = try #require(selection.position(from: start, in: .down, offset: 1) as? UIKitTextPosition).offset
            rows.append(offset)
        }
        let text = host.textView.document.text as NSString
        let starts = ["2\t", "97\t", "274\t", "After"].map { text.range(of: $0).location }
        #expect(zip(rows, starts).allSatisfy { $0 >= $1 } && zip(rows, starts.dropFirst()).allSatisfy { $0 < $1 })
        let above = try #require(selection.position(from: UIKitTextPosition(starts[1]), in: .up, offset: 1) as? UIKitTextPosition)
        #expect((starts[0] ... starts[0] + 1).contains(above.offset))
    }

    @Test("The system highlights whole cells")
    func selectionRects() throws {
        let host = host(source)
        host.textView.prepareForTouches()
        let selection = try #require(host.textView.selectionView)
        let cells = NSUnionRange(range(of: "Mars", in: host), range(of: "Jupiter", in: host))
        let rects = selection.selectionRects(for: UIKitTextRange(cells))
        let frame = try #require(host.textView.controller.layout.tableCell(at: cells.location)?.frame)
        #expect(rects.contains { $0.rect.minX == frame.minX && $0.rect.height == frame.height })
    }
    #endif
}
#endif
