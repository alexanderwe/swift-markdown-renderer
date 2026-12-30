import Foundation
import Testing
@testable import MarkdownRendererCore

struct MarkdownDocumentTests {
    @Test("Parses the common block types")
    func parsesTheCommonBlockTypes() {
        let document = MarkdownDocument(parsing: """
        # Title

        Some *emphasized* and **strong** `code`.

        > Quote

        ```swift extra
        let a = 1

        let b = 2
        ```

        ---
        """)

        #expect(document.blocks.map(\.kind) == [
            .heading(MarkdownHeading(level: 1, content: [.text("Title")])),
            .paragraph([
                .text("Some "), .emphasis([.text("emphasized")]), .text(" and "),
                .strong([.text("strong")]), .text(" "), .code("code"), .text("."),
            ]),
            .blockQuote([
                MarkdownBlock(id: MarkdownBlock.ID(path: [2, 0]), kind: .paragraph([.text("Quote")]), sourceRange: 53 ..< 58),
            ]),
            .codeBlock(MarkdownCodeBlock(language: "swift", code: "let a = 1\n\nlet b = 2")),
            .thematicBreak,
        ])
        #expect(document.text == "Title\nSome emphasized and strong code.\nQuote\nlet a = 1\n\nlet b = 2\n")
    }

    @Test("Parses tables with alignments and fills up short rows")
    func parsesTablesWithAlignmentsAndFillsUpShortRows() throws {
        let document = MarkdownDocument(parsing: """
        | A | B | C |
        |:--|:-:|--:|
        | 1 | **2** | 3 |
        | 4 |
        """)
        guard case let .table(table) = try #require(document.blocks.first).kind else {
            Issue.record("Expected a table")
            return
        }
        #expect(table.alignments == [.leading, .center, .trailing])
        #expect(table.header == [[.text("A")], [.text("B")], [.text("C")]])
        #expect(table.rows == [[[.text("1")], [.strong([.text("2")])], [.text("3")]], [[.text("4")], [], []]])
        #expect(document.text == "A\tB\tC\n1\t2\t3\n4\t\t")
    }

    @Test("Marks only the first segment of a list item")
    func marksOnlyTheFirstSegmentOfAListItem() {
        let document = MarkdownDocument(parsing: """
        3. First

           Second paragraph
        4. Next
           - [x] Done
           - Bullet
        """)
        let markers = document.segments.map { segment in
            segment.containers.map { container -> MarkdownSegment.Marker? in
                if case let .listItem(_, marker, _) = container { marker } else { nil }
            }
        }
        #expect(markers == [[.number(3)], [nil], [.number(4)], [nil, .checkbox(.checked)], [nil, .bullet(level: 1)]])
    }

    @Test("Numbers footnotes in the order they are referenced")
    func numbersFootnotesInTheOrderTheyAreReferenced() throws {
        let document = MarkdownDocument(parsing: "One[^b] two[^a].\n\n[^a]: First\n[^b]: Second")
        guard case let .paragraph(inlines) = try #require(document.blocks.first).kind else {
            Issue.record("Expected a paragraph")
            return
        }
        #expect(inlines.contains(.footnoteReference(number: 1, label: "b")))
        #expect(inlines.contains(.footnoteReference(number: 2, label: "a")))
        let footnotes = document.blocks.compactMap { block -> MarkdownFootnote? in
            if case let .footnote(footnote) = block.kind { footnote } else { nil }
        }
        #expect(footnotes.map(\.number) == [1, 2])
        #expect(footnotes.map(\.label) == ["b", "a"])
    }

    @Test("Segment ranges cover the rendered text")
    func segmentRangesCoverTheRenderedText() {
        let document =
            MarkdownDocument(parsing: "# 👋 Hi\n\nA ![alt](x.png) b\\\nc\n\n- one\n- two\n\n| a | b |\n|--|--|\n| ü | 👩‍👩‍👧 |")
        let text = document.text as NSString
        var expectedStart = 0
        for segment in document.segments {
            #expect(segment.textRange.location == expectedStart)
            expectedStart = NSMaxRange(segment.textRange) + 1
        }
        #expect(expectedStart - 1 == text.length)
        #expect(document.segments.map { text.substring(with: $0.textRange) } == [
            "👋 Hi", "A \u{FFFC} b\u{2028}c", "one", "two", "a\tb\nü\t👩‍👩‍👧",
        ])
    }

    @Test("Splits long code blocks into chunks without losing lines")
    func splitsLongCodeBlocksIntoChunksWithoutLosingLines() {
        let code = (1 ... 200).map { "line \($0)" }.joined(separator: "\n")
        let document = MarkdownDocument(parsing: "```\n\(code)\n```")
        #expect(document.segments.count == 4)
        #expect(document.text == code)
        #expect(Set(document.segments.map(\.id)).count == 4)
    }

    @Test("Survives extreme nesting on a background thread", arguments: [
        String(repeating: ">", count: 20000) + " deep",
        String(repeating: "- ", count: 5000) + "deep",
        String(repeating: "*a ", count: 20000) + String(repeating: "b* ", count: 20000),
        String(repeating: "[", count: 20000) + "x" + String(repeating: "](y)", count: 20000),
    ])
    func survivesExtremeNestingOnABackgroundThread(source: String) async {
        let document = await MarkdownDocument.parse(source)
        #expect(!document.text.isEmpty)
    }
}
