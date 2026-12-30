import Foundation
import Testing
@testable import MarkdownRendererCore

struct TableSegmentTests {
    private func source(rows: Int, columns: Int = 5) -> String {
        let lines = (0 ..< rows).map { row in (0 ..< columns).map { "r\(row)c\($0)" } }
        let table = [(0 ..< columns).map { "h\($0)" }, Array(repeating: "-", count: columns)] + lines
        return table.map { "| \($0.joined(separator: " | ")) |" }.joined(separator: "\n")
    }

    private func chunks(_ document: MarkdownDocument) -> [MarkdownSegment.TableChunk] {
        document.segments.compactMap { segment in
            if case let .table(chunk) = segment.content { chunk } else { nil }
        }
    }

    @Test("Long tables are split without changing the text")
    func longTablesAreSplitWithoutChangingTheText() {
        let document = MarkdownDocument(parsing: "Before\n\n\(source(rows: 100))\n\nAfter")
        let chunks = chunks(document)
        #expect(chunks.count > 5 && chunks.dropLast().allSatisfy { $0.rows.count == chunks[0].rows.count })
        #expect(chunks.map(\.isFirst) == [true] + Array(repeating: false, count: chunks.count - 1))
        #expect(chunks.map(\.isLast) == Array(repeating: false, count: chunks.count - 1) + [true])
        #expect(chunks.map(\.firstRow) == chunks.indices.map { $0 * chunks[0].rows.count })

        let rows = (0 ..< 100).map { row in (0 ..< 5).map { "r\(row)c\($0)" }.joined(separator: "\t") }
        #expect(document.text == (["Before", "h0\th1\th2\th3\th4"] + rows + ["After"]).joined(separator: "\n"))
        for segment in document.segments {
            let text = (document.text as NSString).substring(with: segment.textRange)
            if case let .table(chunk) = segment.content { #expect(text == chunk.renderedText) }
        }
    }

    @Test("A new row keeps the finished parts of a table")
    func aNewRowKeepsTheFinishedParts() {
        for rows in 20 ..< 40 {
            let before = chunks(MarkdownDocument(parsing: source(rows: rows)))
            let after = chunks(MarkdownDocument(parsing: source(rows: rows + 1)))
            #expect(before.dropLast() == after.prefix(before.count - 1))
        }
    }

    @Test("Tables with many columns are split into parts with fewer rows", arguments: [(1, 30), (2, 30), (5, 12), (200, 1)])
    func tablesWithManyColumnsAreSplitIntoSmallerParts(columns: Int, rows: Int) {
        #expect(chunks(MarkdownDocument(parsing: source(rows: 100, columns: columns)))[0].rows.count == rows)
    }

    @Test("The source of a cell is found in every part of a table")
    func theSourceOfACellIsFoundInEveryPart() {
        let source = "Before\n\n\(source(rows: 100))\n\nAfter"
        let document = MarkdownDocument(parsing: source)
        for text in ["h1", "r0c0", "r11c4", "r12c0", "r99c4", "After"] {
            let range = document.sourceRange(forTextRange: (document.text as NSString).range(of: text))
            #expect(String(source.utf8.dropFirst(range.lowerBound).prefix(range.count)) == text)
            #expect((document.text as NSString).substring(with: document.textRange(forSourceRange: range)) == text)
        }
    }

    @Test("Copying does not show where a table was split")
    func copyingDoesNotShowWhereATableWasSplit() {
        let rows = (0 ..< 40).map { row in (0 ..< 5).map { "r\(row)c\($0)" }.joined(separator: "\t") }
        let table = MarkdownDocument(parsing: source(rows: 40))
        #expect(table.plainText(in: NSRange(location: 0, length: 10000)) == (["h0\th1\th2\th3\th4"] + rows)
            .joined(separator: "\n"))
        #expect(table.plainText(in: (table.text as NSString).range(of: "c4\nr11c0\tr11")) == "c4\nr11c0\tr11")

        // Within a single list item, only the text itself is of interest.
        let indented = source(rows: 40).replacing("\n", with: "\n  ")
        let list = MarkdownDocument(parsing: "- \(indented)\n- Next")
        let whole = (list.text as NSString).range(of: table.text)
        #expect(list.plainText(in: whole) == table.text)
        let partial = NSRange(location: whole.location + 1, length: whole.length - 1)
        #expect(list.plainText(in: partial) == String(table.text.dropFirst()))
        let expected = "- " + table.text.replacing("\n", with: "\n    ") + "\n- Next"
        #expect(list.plainText(in: NSRange(location: 0, length: 10000)) == expected)
    }
}
