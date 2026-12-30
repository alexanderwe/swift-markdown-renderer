#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

struct AccessibleTableTests {
    @Test("Finds every cell by its position, and every position by an offset")
    func findsCells() throws {
        let document =
            MarkdownDocument(parsing: "Text\n\n\(TestTables.generated(rows: 50, columns: 3))\n\nText\n\n\(TestTables.small)")
        #expect(document.segments.accessibilityGroups() == [0 ..< 1, 1 ..< 4, 4 ..< 5, 5 ..< 6])
        let table = try #require(AccessibleTable(document.segments[1 ..< 4]))
        #expect(table.rowCount == 51 && table.columnCount == 3)
        let text = document.text as NSString
        let lines = text.components(separatedBy: "\n").dropFirst().prefix(51)
        #expect(text.substring(with: table.textRange) == lines.joined(separator: "\n"))
        for (row, line) in lines.enumerated() {
            for (column, expected) in line.components(separatedBy: "\t").enumerated() {
                let position = AccessibleTable.Position(row: row, column: column)
                let cell = try #require(table.cell(at: position))
                #expect(text.substring(with: cell.textRange) == expected && cell.accessibilityItem.label == expected)
                #expect(table.position(at: cell.textRange.location) == position)
                #expect(table.position(at: NSMaxRange(cell.textRange)) == position)
            }
        }
        #expect(table.cell(at: AccessibleTable.Position(row: 51, column: 0)) == nil)
        #expect(table.cell(at: AccessibleTable.Position(row: 0, column: 3)) == nil)
        #expect(AccessibleTable(document.segments[0 ..< 1]) == nil)
    }

    @Test("Finds the cells with links")
    func findsLinks() throws {
        let document =
            MarkdownDocument(
                parsing: "| a | b |\n|---|---|\n| **[c](https://example.com)** | d |\n| e | [f](https://example.com) |",
            )
        let table = try #require(AccessibleTable(document.segments))
        #expect(table.positionsOfLinks == [
            AccessibleTable.Position(row: 1, column: 0), AccessibleTable.Position(row: 2, column: 1),
        ])
    }
}
#endif
