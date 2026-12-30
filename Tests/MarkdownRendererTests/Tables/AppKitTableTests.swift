#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitTableTests {
    // MARK: - Private Properties
    private let source = "Before the table\n\n\(TestTables.small)\n\nAfter the table"

    // MARK: - Methods
    private func stage(_ source: String, layout: MarkdownTableLayout = .scrolls, width: CGFloat = 320) -> TestStage {
        let stage = TestStage(source, size: CGSize(width: width, height: 400))
        stage.view.tableLayout = layout
        stage.settle()
        return stage
    }

    // MARK: Selection
    @Test("Dragging selects from a paragraph through a table into the next paragraph")
    func draggingThroughATable() throws {
        let stage = stage(source)
        try stage.drag(from: stage.start(of: "the table"), to: [stage.start(of: "1610"), stage.start(of: "ter the")])
        #expect(stage.view.selectedRange == NSUnionRange(stage.range(of: "the table"), stage.range(of: "Af")))
        try stage.drag(from: stage.start(of: "piter"), to: [stage.start(of: "655")])
        #expect(stage.view.selectedRange == stage.range(of: "piter\t97\t1610\nSaturn\t274\t1"))
    }

    @Test("A double click selects a word, and a triple click a whole cell")
    func clicksInCells() throws {
        let stage = stage("| a b | second cell |\n|---|---|\n| c d | fourth cell |")
        try stage.click(at: stage.point(at: "second"), clicks: 2)
        #expect(stage.view.selectedRange == stage.range(of: "second"))
        try stage.click(at: stage.point(at: "second"), clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "second cell"))
        try stage.drag(from: stage.point(at: "second"), to: [stage.point(at: "fourth")], clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "second cell\nc d\tfourth cell"))
        // Next to the text, but still in the cell.
        let frame = try #require(stage.view.controller.layout.tableCell(at: stage.range(of: "c d").location)?.frame)
        try stage.click(at: CGPoint(x: frame.maxX - 2, y: frame.maxY - 2), clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "c d"))
    }

    // MARK: Keyboard
    @Test("The arrow keys move up and down within a column")
    func movingVertically() throws {
        let stage = stage(source)
        try stage.click(at: stage.start(of: "piter"))
        try stage.press(.downArrow, .shift)
        #expect(stage.view.selectedRange == stage.range(of: "piter\t97\t1610\nSa"))
        try stage.press(.downArrow, .shift)
        // Out of the table into the paragraph below.
        #expect(stage.view.selectedRange.map(NSMaxRange) ?? 0 > stage.range(of: "After").location)
        try stage.press(.upArrow, .shift)
        try stage.press(.upArrow, .shift)
        #expect(stage.view.selectedRange == nil || stage.view.selectedRange?.length == 0)
        for _ in 0 ..< 3 { try stage.press(.upArrow, .shift) }
        #expect(stage.view.selectedRange?.location ?? .max < stage.range(of: "Before").upperBound)
    }

    @Test("Moving to the beginning or the end of a line stays in the cell")
    func movingToLineBoundaries() throws {
        let stage = stage("| a | first words |\n|---|---|\n| b | second words |")
        try stage.click(at: stage.start(of: "words"))
        try stage.press(.right, [.shift, .command])
        #expect(stage.view.selectedRange == stage.range(of: "words"))
        try stage.click(at: stage.start(of: "words"))
        try stage.press(.left, [.shift, .command])
        #expect(stage.view.selectedRange == stage.range(of: "first "))
    }

    @Test("Moving by characters and words continues in the next cell")
    func movingHorizontally() throws {
        let stage = stage("| ab | cd ef |\n|---|---|\n| g | h |")
        try stage.click(at: stage.start(of: "b\t"))
        try stage.press(.right, .shift)
        try stage.press(.right, .shift)
        #expect(stage.view.selectedRange == stage.range(of: "b\t"))
        try stage.press(.right, [.shift, .option])
        #expect(stage.view.selectedRange == stage.range(of: "b\tcd"))
        try stage.press(.right, [.shift, .option])
        try stage.press(.right, [.shift, .option])
        #expect(stage.view.selectedRange == stage.range(of: "b\tcd ef\ng"))
    }

    // MARK: Layers
    @Test("The backgrounds of tables lie below the highlight, and only visible ones have layers")
    func backgroundLayers() async throws {
        let stage = stage(TestTables.generated(rows: 200))
        stage.view.tableStyle = InvoiceTableStyle()
        try await stage.settleCompletely()
        let backgrounds = stage.view.layers.unitBackgrounds
        let order = try #require(stage.view.layers.root.sublayers)
        // The highlights of the app are between the backgrounds and the selection.
        let layers = stage.view.layers
        #expect(Array(order[1 ... 4]) == [backgrounds.root, layers.highlights.root, layers.selectionLayer, layers.unitLines.root])
        for y in [0, 2000, stage.view.frame.height - 400] {
            stage.scroll(to: y)
            #expect((1 ... 5).contains(backgrounds.layers.count))
            #expect(backgrounds.root.sublayers?.count == backgrounds.layers.count)
            let area = backgrounds.layers.values.map(\.frame).reduce(CGRect.null) { $0.union($1) }
            #expect(area.minY <= y && area.maxY >= y + 400)
        }
    }

    @Test("Another appearance changes the colors of the lines")
    func backgroundsFollowTheAppearance() throws {
        let stage = stage(source)
        func color() throws -> CGColor? {
            let layer = try #require(stage.view.layers.unitLines.layers.values.first)
            return (layer.sublayers?.last as? CAShapeLayer)?.fillColor
        }
        let light = try color()
        stage.window.appearance = NSAppearance(named: .darkAqua)
        stage.view.viewDidChangeEffectiveAppearance()
        #expect(try color() != light)
    }

    @Test("A table that overflows is drawn beyond the edges of the view, in several pieces")
    func overflowingTablesAreDrawn() throws {
        let source = TestTables.generated(rows: 3, columns: 30)
        let stage = stage(source, layout: .overflows)
        let table = try #require(stage.view.controller.layout.tables.first)
        #expect(table.size.width > 2000 && stage.view.frame.width == 320)
        let layers = stage.view.layers.units.values.map(\.layer)
        #expect(layers.allSatisfy { $0.bounds.width <= UnitTile.maximumLength })
        let units = stage.view.controller.layout.units
        #expect(layers.count == units.count && layers.allSatisfy { $0.frame.maxX > 900 })

        // In a scroll view as wide as the table, the pieces follow the visible area.
        let wide = TestStage(source, size: CGSize(width: 2500, height: 300), isScrolling: false)
        wide.view.tableLayout = .overflows
        wide.view.setFrameSize(CGSize(width: 320, height: 300))
        wide.settle()
        #expect(wide.view.layers.units.count == 3 * units.count)
        let point = CGPoint(x: 1500, y: 50)
        #expect(wide.view.superview.flatMap { wide.view.hitTest(wide.view.convert(point, to: $0)) } === wide.view)
        #expect(stage.view.layers.unitBackgrounds.layers.values.allSatisfy { !$0.masksToBounds })
    }

    @Test("A table that scrolls is cut off at the edges, and its background moves with the text")
    func scrollingTablesAreCutOff() throws {
        let stage = stage(TestTables.wide)
        #expect(stage.view.layers.unitBackgrounds.layers.values.allSatisfy { $0.masksToBounds && $0.frame.width == 320 })
        #expect(stage.view.layers.units.values.allSatisfy { unit in
            unit.layer.superlayer.map { $0.masksToBounds && $0.frame.width == 320 } ?? false
        })
        let content = try #require(stage.view.controller.layout.wideContent(ofUnitAt: 0))
        stage.view.controller.scroll(content.id, to: 100)
        stage.view.updateLayers()
        for backgrounds in [stage.view.layers.unitBackgrounds, stage.view.layers.unitLines] {
            #expect(!backgrounds.layers.isEmpty && backgrounds.layers.values.allSatisfy { $0.bounds.minX == 100 })
        }
        #expect(stage.view.layers.units.values.allSatisfy { $0.layer.superlayer?.bounds.minX == 100 })
    }
}

@MainActor
struct AppKitTableAccessibilityTests {
    private func table(in stage: TestStage) throws -> TableAccessibilityElement {
        try #require(stage.view.accessibilityChildren()?.compactMap { $0 as? TableAccessibilityElement }.first)
    }

    @Test("A long table is one element with rows, columns and cells")
    func structure() throws {
        let stage = TestStage("Text\n\n\(TestTables.generated(rows: 100))\n\nText")
        #expect(stage.view.accessibilityChildren()?.count == 3)
        let table = try table(in: stage)
        #expect(table.accessibilityRole() == .table && table.accessibilityParent() as? MarkdownTextView === stage.view)
        #expect(table.accessibilityRowCount() == 101 && table.accessibilityColumnCount() == 5)
        let rows = try #require(table.accessibilityRows() as? [TableRowAccessibilityElement])
        #expect(rows.count == 101 && rows.allSatisfy { $0.accessibilityRole() == .row })
        #expect(rows.map { $0.accessibilityIndex() } == Array(0 ... 100))

        // From row 80 on, everything is still estimated.
        let cell = try #require(rows[80].accessibilityChildren()?[2] as? TableCellAccessibilityElement)
        #expect(cell.accessibilityRole() == .cell && cell.accessibilityParent() as? TableRowAccessibilityElement === rows[80])
        #expect(cell.accessibilityRowIndexRange() == NSRange(location: 80, length: 1))
        #expect(cell.accessibilityColumnIndexRange() == NSRange(location: 2, length: 1))
        #expect(cell.text.accessibilityValue() as? String == "Delta and more 79")
        #expect(cell.text.textRange == stage.range(of: "Delta and more 79"))
        let header = try #require(cell.accessibilityColumnHeaderUIElements()?.first as? TableCellAccessibilityElement)
        #expect(header.text.accessibilityValue() as? String == "Column 2")
        #expect(table.accessibilityCell(forColumn: 2, row: 80) as? TableCellAccessibilityElement === cell)
        let columns = try #require(table.accessibilityColumns() as? [TableColumnAccessibilityElement])
        #expect(columns.count == 5 && columns[2].accessibilityHeader() as? TableCellAccessibilityElement === header)
        #expect(columns[2].accessibilityChildren()?.count == 101)
    }

    @Test("Cells have the frame they have on screen, and contain their links")
    func framesAndLinks() throws {
        let stage = TestStage("Text\n\n\(TestTables.formatted)", size: CGSize(width: 600, height: 500))
        let table = try table(in: stage)
        let cell = try #require(table.cell(at: AccessibleTable.Position(row: 1, column: 2)))
        let layout = stage.view.controller.layout
        let expected = try #require(layout.tableCell(at: stage.range(of: "Strong").location)?.frame)
        #expect(cell.accessibilityFrame() == stage.window.convertToScreen(stage.view.convert(expected, to: nil)))
        #expect(table.accessibilityFrame().contains(cell.accessibilityFrame()))

        let link = try #require(table.links.first)
        #expect(table.links.count == 1 && link.accessibilityLabel() == "link" && link.link.range == stage.range(of: "link"))
        #expect(cell.text.links.first === link)
        let point = CGPoint(x: link.accessibilityFrame().midX, y: link.accessibilityFrame().midY)
        #expect(stage.view.accessibilityHitTest(point) as? LinkAccessibilityElement === link)
        let corner = CGPoint(x: cell.accessibilityFrame().minX + 3, y: cell.accessibilityFrame().midY)
        #expect(stage.view.accessibilityHitTest(corner) as? UnitAccessibilityElement === cell.text)

        let parameters = NSAccessibilityCustomRotor.SearchParameters()
        parameters.searchDirection = .next
        let rotor = stage.view.accessibilityRotors
        #expect(rotor.rotor(rotor.links, resultFor: parameters)?.targetElement as? LinkAccessibilityElement === link)
    }

    @Test("Cells stay the same while rows arrive")
    func cellsStayTheSame() throws {
        let stage = TestStage(TestTables.generated(rows: 12))
        let before = try table(in: stage)
        let cell = try #require(before.cell(at: AccessibleTable.Position(row: 12, column: 4)))
        stage.view.document = MarkdownDocument(parsing: TestTables.generated(rows: 13).replacing(
            "Epsilon 11",
            with: "Epsilon 11 changed",
        ))
        let after = try table(in: stage)
        #expect(after === before && after.accessibilityRowCount() == 14)
        #expect(after.cell(at: AccessibleTable.Position(row: 12, column: 4)) === cell)
        stage.view.document = MarkdownDocument(parsing: TestTables.small)
        #expect(try table(in: stage).accessibilityRows()?.count == 4)
    }
}

/// Writes images of the view with selected tables. See ``TableSnapshots``.
@MainActor
struct AppKitTableSnapshots {
    @Test("Writes snapshots of selected tables", .enabled(if: TableSnapshots.directory != nil))
    func writesSnapshots() async throws {
        let source = "A paragraph before the table\n\n\(TestTables.formatted)\n\nA paragraph after the table\n\n\(TestTables.small)"
        for (name, style) in [("automatic", .automatic), ("custom", InvoiceTableStyle())] as [(String, any MarkdownTableStyle)] {
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                let stage = TestStage(source, size: CGSize(width: 420, height: 700))
                stage.window.appearance = NSAppearance(named: appearance)
                stage.view.tableStyle = style
                stage.view.tableLayout = .wraps
                try await stage.settleCompletely()
                stage.window.makeFirstResponder(stage.view)
                let start = stage.range(of: "before").location
                stage.view.selectedRange = NSRange(location: start, length: stage.range(of: "paragraph after").location - start)
                try await Task.sleep(for: .milliseconds(10))
                guard let directory = TableSnapshots.directory else { return }
                stage.image().write(to: URL(filePath: directory).appending(path: "appkit-\(name)-\(appearance.rawValue).png"))
            }
        }
    }
}
#endif
