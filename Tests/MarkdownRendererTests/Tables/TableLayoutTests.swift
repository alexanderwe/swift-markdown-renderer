#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct TableLayoutTests {
    // MARK: - Private Properties
    /// Sixty tables with text between them, so that most of them are far below the visible area.
    private static let manyTables = (0 ..< 60)
        .map { "Text \($0)\n\n" + TestTables.generated(rows: 6).replacing("Alpha", with: "Table\($0)") }
        .joined(separator: "\n\n")

    // MARK: - Methods
    private func layout(
        _ source: String,
        width: CGFloat = 361,
        style: RenderStyle = RenderStyle(table: .automatic),
    ) -> DocumentLayout {
        LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: width, style: style))
    }

    // MARK: Many tables
    @Test("A line break makes a row higher and its column narrower", arguments: [MarkdownTableLayout.scrolls, .wraps])
    func aLineBreakMakesARowHigher(tableLayout: MarkdownTableLayout) throws {
        func table(_ cell: String) throws -> TableUnitContent {
            let style = RenderStyle(table: .automatic, layout: tableLayout)
            return try #require(layout("| a | b |\n|---|---|\n| \(cell) | c |", style: style).units[0]
                .content as? TableUnitContent)
        }
        let (broken, whole, longest) = try (
            table("Some words<br>and more words"),
            table("Some words and more words"),
            table("and more words"),
        )
        #expect(broken.size.width < whole.size.width && broken.size.width == longest.size.width)
        #expect(broken.size.height > whole.size.height + 10)
    }

    @Test("Only visible tables are measured on the main thread, and the others in the background")
    func onlyVisibleTablesAreMeasuredOnTheMainThread() async throws {
        let engine = LayoutEngine.isolated()
        var request = LayoutRequest(Self.manyTables, style: RenderStyle(table: .automatic))
        func unmeasured(_ layout: DocumentLayout) -> [Int] {
            layout.units.indices.filter { index in
                guard case .table = layout.units[index].segment.content else { return false }
                return layout.units[index].key.identity.table == nil
            }
        }
        // Repeated calls lay out everything that is visible, also with a budget that is far too short.
        var first = engine.layout(request, budget: .nanoseconds(1))
        while first.units[first.unitIndices(in: request.visibleRect)].contains(where: { $0.content == nil }) {
            first = engine.layout(request, reusing: first, budget: .nanoseconds(1))
        }
        #expect(unmeasured(first).count > 50 && !first.tables.isEmpty)
        // The estimate is good enough for a scroll bar.
        let complete = try await engine.completeLayout(request, reusing: first)
        #expect(unmeasured(complete).isEmpty && complete.isComplete)
        #expect(abs(first.size.height / complete.size.height - 1) < 0.2)

        // From now on, all tables are known, also after a change.
        request = LayoutRequest(Self.manyTables + "\n\nMore", style: request.style)
        #expect(unmeasured(engine.layout(request, reusing: complete, budget: .zero)).isEmpty)
    }

    @Test("A table that becomes visible gets the same layout as in the background")
    func tablesThatBecomeVisibleGetTheSameLayout() async throws {
        let complete = try await LayoutEngine.isolated()
            .completeLayout(LayoutRequest(Self.manyTables, style: RenderStyle(table: .automatic)))
        let request = LayoutRequest(Self.manyTables, style: RenderStyle(table: .automatic))
        let layout = LayoutEngine.isolated().finishedLayout(request)
        #expect(layout.isComplete && layout.size == complete.size)
        #expect(layout.units.map(\.key) == complete.units.map(\.key) && layout.units.map(\.frame) == complete.units.map(\.frame))
    }

    // MARK: Columns
    @Test("A small table is only as wide as its content, and its text stays on one line")
    func aSmallTableIsAsWideAsItsContent() throws {
        for tableLayout in [MarkdownTableLayout.scrolls, .overflows, .wraps] {
            let layout = layout(TestTables.small, style: RenderStyle(table: .automatic, layout: tableLayout))
            let table = try #require(layout.tables.first)
            #expect(table.size.width > 200 && table.size.width < 300)
            #expect(table.cells.allSatisfy { $0.text.size.height < 25 })
            #expect(!layout.units[0].isClipped)
        }
    }

    @Test("A wide table scrolls, overflows or wraps")
    func aWideTable() {
        let scrolling = layout(TestTables.wide).units[0]
        #expect(scrolling.isClipped && scrolling.visibleFrame == scrolling.frame && scrolling.frame.width == 361)

        let overflowing = layout(TestTables.wide, style: RenderStyle(table: .automatic, layout: .overflows))
        let unit = overflowing.units[0]
        #expect(!unit.isClipped && unit.visibleFrame.width == unit.content?.size.width && unit.visibleFrame.width > 700)
        // The text around the table must not become wider.
        #expect(overflowing.width == 361)

        let wrapping = layout(TestTables.wide, style: RenderStyle(table: .automatic, layout: .wraps)).units[0]
        #expect(!wrapping.isClipped && wrapping.content?.size.width == 361)
    }

    @Test("All parts of a long table have the same columns, even if a cell far below is the widest")
    func longTablesHaveEqualColumns() throws {
        let source = TestTables.generated(rows: 100) + "\n| The widest cell of all | b | c | d | e |"
        let tables = layout(source, width: 1200).tables
        #expect(tables.count == 9)
        #expect(Set(tables.map(\.format.columnWidths)).count == 1)
        #expect(tables.allSatisfy { $0.cells.allSatisfy { $0.text.size.height < 25 } })
        let widest = try #require(tables.last?.cells.suffix(5).first)
        #expect(widest.text.size.width.rounded(.up) + 24 == widest.frame.width)
    }

    @Test("A column is wide enough for its widest cell", arguments: [
        "`describes`", "**`describes`**", "`one` `two`", "**words**", "*words*", "[`code`](https://example.com)", "a `code` b",
    ])
    func columnsAreWideEnough(cell: String) {
        // Other columns make the table too wide for the screen.
        let row = "| " + Array(repeating: cell, count: 20).joined(separator: " | ") + " |\n"
        let source = row + "|" + String(repeating: ":--|:-:|--:|--|", count: 5) + "\n" + row
        for size in stride(from: 11.0, through: 24, by: 1) {
            let cells = layout(source, style: RenderStyle(table: .automatic, font: .system(size: size))).tables.flatMap(\.cells)
            #expect(cells.count == 40 && cells.allSatisfy { $0.text.size.height < 1.8 * size }, "size \(size)")
        }
    }

    @Test("Parts of a table follow each other without a gap")
    func partsHaveNoGap() {
        let layout = layout(TestTables.generated(rows: 40))
        #expect(layout.units.count > 2)
        for (previous, next) in zip(layout.units, layout.units.dropFirst()) {
            #expect(previous.frame.maxY == next.frame.minY)
        }
    }

    @Test("Text of different sizes stands on the same line")
    func baselinesAreAligned() throws {
        struct MixedStyle: MarkdownTableStyle {
            func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance { MarkdownTableAppearance() }
            func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
                MarkdownTableCellAppearance(font: .system(size: [30, 12, 17][configuration.column]))
            }
        }
        let table = try #require(layout(TestTables.small, style: RenderStyle(table: MixedStyle())).tables.first)
        for row in 0 ..< 4 {
            let baselines = table.cells.filter { $0.row == row }.map { $0.textOrigin.y + $0.text.firstBaseline }
            #expect((baselines.max() ?? 0) - (baselines.min() ?? 0) <= 1)
        }
    }

    @Test("An empty cell does not make its row higher")
    func emptyCells() throws {
        let table = try #require(layout("| a | b |\n|---|---|\n| a | b |\n| | b |\n| | |").tables.first)
        let heights = [1, 2, 3].map { row in table.cells[2 * row].frame.height }
        #expect(heights[0] == heights[1] && heights[2] > 30)
        #expect(table.cells[4].textOrigin.y.distance(to: table.cells[5].textOrigin.y) <= 0)
    }

    @Test("A right-to-left table begins on the right, and shows its first column at the beginning")
    func rightToLeft() throws {
        var style = RenderStyle(table: .grid)
        style.layoutDirection = .rightToLeft
        let small = try #require(layout("| 1 | 2 |\n|---|---|\n| 3 | 4 |", style: style).tables.first)
        #expect(small.frame.maxX == 361)
        #expect(small.cells[0].frame.minX == small.cells[1].frame.maxX && small.cells[0].frame.maxX == 360)

        for tableLayout in [MarkdownTableLayout.scrolls, .overflows] {
            style.tableLayout = tableLayout
            let unit = layout(TestTables.generated(rows: 3).filter { !$0.isLetter }, width: 100, style: style).units[0]
            let table = try #require(unit.content as? TableUnitContent)
            #expect(table.size.width > 100)
            #expect(unit.documentRect(for: table.frame).maxX == unit.frame.maxX)
        }
    }

    // MARK: Work
    @Test("Other colors keep the layout of the text")
    func otherColorsKeepTheText() {
        let engine = LayoutEngine.isolated()
        let source = TestTables.formatted
        let first = engine.finishedLayout(LayoutRequest(source, style: RenderStyle(table: InvoiceTableStyle())))
        let layouts = engine.cache.statistics.layouts
        let other = RenderStyle(table: InvoiceTableStyle(accent: .purple))
        let second = engine.finishedLayout(LayoutRequest(source, style: other), reusing: first)
        // Only the table around the texts is new.
        #expect(engine.cache.statistics.layouts == layouts + 1)
        #expect(zip(first.tables[0].cells, second.tables[0].cells).allSatisfy { $0.text === $1.text })
        #expect(first.size == second.size)

        let padded = RenderStyle(table: InvoiceTableStyle(padding: 20))
        let wider = engine.finishedLayout(LayoutRequest(source, style: padded))
        #expect(wider.tables[0].size.width > first.tables[0].size.width)
    }

    @Test("A new row does not lay out the others again")
    func aNewRowDoesNotLayOutTheOthers() {
        let engine = LayoutEngine.isolated()
        let source = TestTables.generated(rows: 60)
        var layout = engine.finishedLayout(LayoutRequest(source))
        let before = layout
        let layouts = engine.cache.statistics.layouts
        layout = engine.finishedLayout(LayoutRequest(source + "\n| new | row | with | five | cells |"), reusing: layout)
        // Five cells and the last part of the table.
        #expect(engine.cache.statistics.layouts == layouts + 6)
        #expect(zip(before.units, layout.units).dropLast().allSatisfy { $0.content === $1.content })

        // A wider column moves the texts of the others, but only changes those with several lines.
        let wide = engine.finishedLayout(
            LayoutRequest(source + "\n| new row that is quite wide | a | b | c | d |"),
            reusing: layout,
        )
        #expect(wide.tables[0].format.columnWidths[0] > layout.tables[0].format.columnWidths[0])
        #expect(zip(wide.tables[0].cells, layout.tables[0].cells).allSatisfy { $0.text === $1.text })
    }

    @Test("The first screen of a long table only lays out what is visible")
    func theFirstScreenIsFast() {
        let engine = LayoutEngine.isolated()
        let layout = engine.layout(LayoutRequest(TestTables.generated(rows: 1000)), reusing: .empty, budget: .milliseconds(1))
        #expect(!layout.isComplete && !layout.tables.isEmpty)
        #expect(engine.cache.statistics.layouts < 500)
        // The estimate has to be good, otherwise the text jumps while scrolling.
        let finished = engine.finishedLayout(LayoutRequest(TestTables.generated(rows: 1000)))
        #expect(abs(layout.size.height / finished.size.height - 1) < 0.03)
        #expect(layout.tables.first?.format.columnWidths == finished.tables[0].format.columnWidths)
    }

    @Test("While the text of a cell grows, its previous versions leave the cache")
    func previousVersionsLeaveTheCache() {
        let engine = LayoutEngine.isolated()
        var layout = DocumentLayout.empty
        let text = "A cell with a lot of text that arrives piece by piece"
        for end in text.indices {
            let source = "| a | b |\n|---|---|\n| c | " + text[...end]
            layout = engine.finishedLayout(LayoutRequest(source), reusing: layout)
        }
        #expect(engine.cache.statistics.count < 12)
    }

    // MARK: Positions
    @Test("Every offset has a caret inside of its cell, and a point on it leads back")
    func offsetsAndPointsMatch() throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            var style = RenderStyle(table: .grid, layout: .wraps)
            style.layoutDirection = direction
            let table = try #require(layout(TestTables.formatted, style: style).tables.first)
            for cell in table.cells {
                for offset in cell.range.location ... NSMaxRange(cell.range) {
                    let caret = table.caretRect(at: offset)
                    #expect(cell.frame.insetBy(dx: -1, dy: 0).contains(CGPoint(x: caret.midX, y: caret.midY)))
                    #expect(table.cell(at: offset)?.range == cell.range)
                }
                let middle = CGPoint(x: cell.frame.midX, y: cell.frame.midY)
                #expect(cell.contains(table.textOffset(closestTo: middle)))
            }
        }
    }

    @Test("Links and attachments keep their positions in the document")
    func linksAndAttachments() throws {
        let layout = layout(TestTables.formatted)
        let table = try #require(layout.tables.first)
        let text = MarkdownDocument(parsing: TestTables.formatted).text as NSString
        #expect(table.links().map { text.substring(with: $0.range) } == ["link"])
        let rect = try #require(table.textRects(for: text.range(of: "link")).first)
        #expect(table.link(at: CGPoint(x: rect.midX, y: rect.midY))?.destination == "https://example.com/strong")
        #expect(table.link(at: CGPoint(x: rect.midX, y: rect.midY + 40)) == nil)
        #expect(table.attachments.count == 2)
        for attachment in table.attachments {
            let cell = try #require(table.cell(at: attachment.offset))
            #expect(cell.frame.contains(attachment.frame))
        }
    }

    // MARK: Selection
    @Test("A selection highlights whole cells in between, and the characters of the first and the last one")
    func selectionRects() throws {
        let source = "Before\n\n\(TestTables.small)\n\nAfter"
        let layout = layout(source)
        let table = try #require(layout.tables.first)
        let text = MarkdownDocument(parsing: source).text as NSString
        func rects(from start: String, to end: String) -> [CGRect] {
            let start = text.range(of: start).location
            return layout.selectionRects(for: NSRange(location: start, length: NSMaxRange(text.range(of: end)) - start))
        }
        func frame(_ row: Int, _ column: Int) -> CGRect {
            layout.units[1].documentRect(for: table.cells[row * 3 + column].frame)
        }

        // Within a cell and for all of its text, the highlight looks like in a paragraph.
        let lineHeight = table.cells[6].text.size.height
        #expect(rects(from: "piter", to: "piter").map { abs($0.height - lineHeight) < 1 } == [true])
        #expect(try #require(rects(from: "Jupiter", to: "Jupiter").first).width < frame(2, 0).width - 20)

        let several = rects(from: "piter", to: "Satu")
        #expect(several.count == 3)
        #expect(several[1] == frame(2, 1).union(frame(2, 2)))
        #expect(several[0].height <= lineHeight && several[2].height <= lineHeight)

        // From a paragraph to another one, the whole table is highlighted, but not the space beside it.
        let everything = rects(from: "fore", to: "Aft")
        #expect(everything.count == 6)
        #expect(everything[1 ... 4].reduce(.null) { $0.union($1) } == layout.units[1].documentRect(for: table.frame).insetBy(
            dx: 1,
            dy: 1,
        ))
        #expect(everything[0].maxX == 361)
    }

    @Test("Selected text of a table that overflows is highlighted beyond the edge")
    func selectionOfAnOverflowingTable() {
        let range = NSRange(location: 0, length: MarkdownDocument(parsing: TestTables.wide).text.utf16.count)
        let overflowing = layout(TestTables.wide, style: RenderStyle(table: .automatic, layout: .overflows))
        #expect(overflowing.selectionRects(for: range).allSatisfy { $0.maxX > 700 })
        #expect(overflowing.isOverflowing(at: CGPoint(x: 700, y: 10)) && !overflowing.isOverflowing(at: CGPoint(x: 5000, y: 10)))
        #expect(layout(TestTables.wide).selectionRects(for: range).allSatisfy { $0.maxX <= 361 })
    }

    @Test("Moving down and up stays in the column and visits every line")
    func movingThroughLines() throws {
        let source = TestTables.generated(rows: 40, columns: 3).replacing(
            "Gamma 20",
            with: "Gamma 20 with more words, enough for three lines",
        )
        let layout = layout(source, style: RenderStyle(table: .automatic, layout: .wraps))
        #expect(layout.units.count > 2)
        for isBelow in [true, false] {
            let last = try #require(layout.units.last)
            var offset = try isBelow ? 0 : last.segment.textRange.location + #require(layout.tables.last?.cells.last).range
                .location
            var rows: [CGFloat] = []
            let column = layout.tableCell(at: offset)?.frame.minX
            while let cell = layout.tableCell(at: offset), cell.frame.minX == column {
                rows.append(layout.caretRect(at: offset).minY)
                let caret = layout.caretRect(at: offset)
                let index = try #require(layout.unitIndex(forTextOffset: offset))
                // The next part of the table follows without a gap.
                let y = layout.line(nextTo: caret, inUnitAt: index, isBelow: isBelow)
                    ?? (isBelow ? layout.units[index].frame.maxY + 1 : layout.units[index].frame.minY - 1)
                guard (0 ..< layout.size.height).contains(y) else { break }
                offset = layout.textOffset(closestTo: CGPoint(x: caret.minX, y: y))
            }
            #expect(rows == (isBelow ? rows.sorted() : rows.sorted().reversed()) && Set(rows).count == rows.count)
            #expect(rows.count >= 41)
        }
    }

    // MARK: Drawing
    private func image(of layout: DocumentLayout, reveals: [Reveal] = [], appearance: TestAppearance = .light) -> TestImage {
        TestImage(size: CGSize(width: layout.width, height: layout.size.height), appearance: appearance) { context in
            var environment = DrawingEnvironment.test
            environment.reveals = reveals
            layout.draw(
                in: context,
                dirtyRect: CGRect(x: 0, y: 0, width: 2000, height: layout.size.height),
                environment: environment,
            )
        }
    }

    @Test("Backgrounds, lines and the border are drawn where they belong, and corners are cut off")
    func drawsBackgroundsAndLines() throws {
        struct ColorfulStyle: MarkdownTableStyle {
            func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
                let line = MarkdownStroke(color: Color(red: 0, green: 0, blue: 1), width: 3)
                return MarkdownTableAppearance(border: line, cornerRadius: 12, rowSeparator: line, columnSeparator: line)
            }

            func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
                let isRed = (configuration.row + configuration.column).isMultiple(of: 2)
                return MarkdownTableCellAppearance(
                    background: isRed ? Color(red: 1, green: 0, blue: 0) : Color(red: 0, green: 1, blue: 0),
                    foreground: .clear,
                )
            }
        }
        let layout = layout("| a | b |\n|---|---|\n| c | d |", style: RenderStyle(table: ColorfulStyle()))
        let table = try #require(layout.tables.first)
        let image = image(of: layout)
        func color(_ x: CGFloat, _ y: CGFloat) -> [UInt8] {
            let offset = (Int(y * 2) * image.width + Int(x * 2)) * 4
            return Array(image.pixels[offset ..< offset + 4])
        }
        let (red, green, blue): ([UInt8], [UInt8], [UInt8]) = ([255, 0, 0, 255], [0, 255, 0, 255], [0, 0, 255, 255])
        let frames = table.cells.map(\.frame)
        #expect(color(frames[0].midX, frames[0].minY + 4) == red && color(frames[1].midX, frames[1].minY + 4) == green)
        #expect(color(frames[2].midX, frames[2].maxY - 2) == green && color(frames[3].midX, frames[3].maxY - 2) == red)
        #expect(color(frames[1].minX + 1, frames[1].midY) == blue && color(frames[2].midX, frames[2].minY + 1) == blue)
        #expect(color(1, table.size.height / 2) == blue && color(table.size.width - 1, table.size.height / 2) == blue)
        #expect(color(0, 0)[3] == 0 && color(table.size.width - 1, table.size.height - 1)[3] == 0)
        #expect(image.bounds { $3 > 0 } == table.frame)
    }

    @Test("Cells with the color of their table have no holes")
    func cellsWithTheColorOfTheTable() throws {
        struct OpaqueStyle: MarkdownTableStyle {
            func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance {
                MarkdownTableAppearance(background: .black, border: MarkdownStroke(color: .black), cornerRadius: 60)
            }

            func cellAppearance(configuration _: CellConfiguration) -> MarkdownTableCellAppearance {
                MarkdownTableCellAppearance(background: .black)
            }
        }
        let layout = layout(TestTables.small, style: RenderStyle(table: OpaqueStyle()))
        let table = try #require(layout.tables.first)
        let image = image(of: layout)
        for y in stride(from: 1, to: table.size.height, by: 7) {
            let offset = (Int(y * 2) * image.width + Int(table.frame.midX * 2)) * 4
            #expect(image.pixels[offset + 3] == 255)
        }
    }

    @Test("A table that is split looks the same as in one piece")
    func partsHaveNoVisibleSeams() {
        // Tables with more columns are split more often.
        let layout = layout(TestTables.generated(rows: 60, columns: 2), style: RenderStyle(table: InvoiceTableStyle()))
        #expect(layout.units.count == 3)
        let border = image(of: layout).bounds { red, _, blue, alpha in alpha > 200 && red > 200 && blue < 80 }
        #expect(border.height == layout.size.height)
        let image = image(of: layout)
        // The left border has no gaps apart from the rounded corners.
        for y in Int(2 * 15) ..< image.height - 2 * 15 {
            #expect(image.pixels[y * image.width * 4 + 2 * 4 + 3] == 255)
        }
    }

    @Test("The style colors the text of a cell, but not its links")
    func drawsTextColors() {
        struct RedStyle: MarkdownTableStyle {
            func tableAppearance(configuration _: TableConfiguration) -> MarkdownTableAppearance { MarkdownTableAppearance() }
            func cellAppearance(configuration: CellConfiguration) -> MarkdownTableCellAppearance {
                MarkdownTableCellAppearance(foreground: configuration.isHeader ? nil : Color(red: 1, green: 0, blue: 0))
            }
        }
        let engine = LayoutEngine.isolated()
        let source = "| Head |\n|---|\n| Text |\n| [Link](https://example.com) |"
        let isRed = { (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) in
            alpha > 200 && red > 200 && green < 50 && blue < 50
        }
        let colored = engine.finishedLayout(LayoutRequest(source, style: RenderStyle(table: RedStyle())))
        let red = image(of: colored).bounds(where: isRed)
        #expect(colored.tables[0].cells[1].frame.contains(red))
        // The cells share their text with a style without colors.
        let plain = engine.finishedLayout(LayoutRequest(source, style: RenderStyle(table: .plain)))
        #expect(image(of: plain).bounds(where: isRed).isNull)
        #expect(image(of: colored).bounds(where: isRed) == red)
    }

    @Test("A row fades in together with its background")
    func rowsFadeIn() throws {
        let source = "| a | b |\n|---|---|\n| c | d |\n| e | f |"
        let layout = layout(source, style: RenderStyle(table: InvoiceTableStyle()))
        let length = MarkdownDocument(parsing: source).text.utf16.count
        let hidden = MarkdownStreamingAppearance(opacity: 0)
        let last = try #require(layout.tables.first?.cells.last?.frame)
        let image = image(of: layout, reveals: [Reveal(range: length - 4 ..< length, appearance: hidden)])
        let whole = self.image(of: layout)
        func alpha(_ image: TestImage) -> UInt8 {
            image.pixels[(Int(last.midY * 2) * image.width + Int((last.minX + 5) * 2)) * 4 + 3]
        }
        #expect(alpha(image) < 20 && alpha(whole) > 60)
    }
}
#endif
