import Foundation
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// Finding the blocks that an app replaces in a document.
struct CustomBlockTests {
    private func found<Content>(
        _ type: MarkdownBlockType<Content>,
        in document: MarkdownDocument,
    ) -> [MarkdownCustomBlock<Content>] {
        document.customBlocks(of: [type.kind]).compactMap { document.content(of: $0, as: type) }
    }

    /// Whether every block of a type is complete.
    private func completeness(_ type: MarkdownBlockType<some Any>, whileReceiving source: String) -> [Bool] {
        var parser = MarkdownIncrementalParser()
        parser.append(source)
        return found(type, in: parser.provisionalDocument).map(\.isComplete)
    }

    @Test("Finds code by its language, whatever the case, and all code without one")
    func findsCodeByItsLanguage() {
        let document = MarkdownDocument(parsing: "```Mermaid\na\n```\n\n```swift\nb\n```\n\n    c\n\n- ~~~mermaid\n  d\n  ~~~")
        #expect(found(.codeBlock(language: "mermaid"), in: document).map(\.content.code) == ["a", "d"])
        #expect(found(.codeBlock(language: "MERMAID"), in: document).map(\.content.language) == ["Mermaid", "mermaid"])
        #expect(found(.codeBlock, in: document).map(\.content.code) == ["a", "b", "c", "d"])
        let both = document.customBlocks(of: [.codeBlock(language: nil), .codeBlock(language: "swift")])
        #expect(both.map(\.kind) == [.codeBlock(language: nil), .codeBlock(language: "swift")] + [
            .codeBlock(language: nil),
            .codeBlock(language: nil),
        ])
    }

    @Test("Finds tables, images and formulas on their own")
    func findsOtherBlocks() throws {
        let document = MarkdownDocument(parsing: """
        | a | b |
        |---|--:|
        | 1 | **2** |

        ![A cat](cat.png "Title")

        Text ![no](no.png) and [![no](no.png)](https://example.com)

        [![no](no.png)](https://example.com)

        $$
        x^2
        $$
        """)
        let table = try #require(found(.table, in: document).first?.content)
        #expect(table.header.map(\.renderedText) == ["a", "b"] && table.rows.map { $0.map(\.renderedText) } == [["1", "2"]])
        #expect(table.alignments == [.none, .trailing])
        #expect(found(.image, in: document).map(\.content.source) == ["cat.png"])
        #expect(found(.math, in: document).map(\.content) == ["x^2"])
    }

    // MARK: HTML
    @Test("Finds HTML on lines of its own, also if Markdown calls it a paragraph", arguments: [
        ("<video src=\"a.mp4\">\n</video>", "video"), ("<video src=\"a.mp4\"></video>", "video"), ("<IMG src=\"a.png\">", "img"),
        ("<img src=\"a.png\"> <img src=\"b.png\">", "img"), ("<b></b>\n<i></i>", "b"), ("<details>\nText\n</details>", "details"),
        ("<my-chart></my-chart>", "my-chart"), ("<!-- a\n\nb -->", nil), ("</div>", nil),
    ])
    func findsHTML(source: String, element: String?) {
        let document = MarkdownDocument(parsing: "Text\n\n\(source)\n\nText")
        #expect(found(.html, in: document).map(\.content) == [source] && found(.html, in: document).map(\.source) == [source])
        #expect(found(.html(element: element ?? "p"), in: document).count == (element == nil ? 0 : 1))
        #expect(found(.html(element: "other"), in: document).isEmpty)
        #expect(document.customBlocks(of: [.html(element: nil), .html(element: element)])
            .map(\.kind) == [.html(element: element)])
    }

    @Test("HTML next to text is not a block", arguments: [
        "Press <kbd>C</kbd>", "<b>Bold</b>", "<b></b> and text", "# <b></b>", "<https://example.com>", "`<b>`",
        "```html\n<b></b>\n```",
        "<img src=\"a.png\"> ![A cat](cat.png)", "\\<b>", "<b></b> <3", "| a |\n|---|\n| <b></b> |",
    ])
    func ignoresHTMLInText(source: String) {
        #expect(found(.html, in: MarkdownDocument(parsing: source)).isEmpty)
    }

    @Test("An element with empty lines consists of several blocks, and HTML can be in other blocks")
    func findsPartsOfHTML() {
        let details = MarkdownDocument(parsing: "<details>\n<summary>A</summary>\n\n*Text*\n\n</details>")
        #expect(found(.html, in: details).map(\.content) == ["<details>\n<summary>A</summary>", "</details>"])
        #expect(found(.html(element: "DETAILS"), in: details).count == 1)
        let nested = MarkdownDocument(parsing: "> <div>\n> a\n> </div>\n\n- <video></video>\n\n<i></i>\n$$x$$\n<b></b>")
        #expect(found(.html, in: nested).map(\.content) == ["<div>\na\n</div>", "<video></video>", "<i></i>", "<b></b>"])
        #expect(found(.html, in: nested).map(\.source).suffix(3) == ["<video></video>", "<i></i>", "<b></b>"])
    }

    @Test("Long blocks are one block with everything in it")
    func longBlocksAreOneBlock() {
        let code = (0 ..< 500).map { "line \($0)" }.joined(separator: "\n")
        let document = MarkdownDocument(parsing: "Text\n\n```\n\(code)\n```\n\n\(TestTables.generated(rows: 120))\n\nText")
        let blocks = document.customBlocks(of: [.codeBlock(language: nil), .table])
        #expect(blocks.count == 2 && blocks.allSatisfy { $0.segments.count > 1 })
        #expect(blocks[0].segments.lowerBound == 1 && blocks[1].segments.upperBound == document.segments.count - 1)
        #expect(blocks[0].segments.upperBound == blocks[1].segments.lowerBound)
        #expect(blocks[0].textRange.length == code.utf16.count)
        #expect(document.content(of: blocks[0], as: .codeBlock)?.content.code == code)
        #expect(document.content(of: blocks[1], as: .table)?.content.rows.count == 120)
    }

    @Test("The source is what was written, also in lists, quotes and footnotes")
    func theSourceIsWhatWasWritten() {
        let code = "```a\n1\n```"
        let document =
            MarkdownDocument(
                parsing: "é [^1]\n\n\(code)\n\n- Text\n\n  ```a\n  2\n  ```\n\n[^1]: Note\n\n    ```a\n    3\n    ```\n",
            )
        let blocks = found(.codeBlock, in: document)
        #expect(blocks.map(\.content.code) == ["1", "2", "3"])
        #expect(blocks[0].source == code)
        #expect(blocks[1].source.hasPrefix("```a\n") && blocks[1].source.hasSuffix("2\n  ```"))
        #expect(blocks[2].source.contains("3"))
        #expect(found(.math, in: MarkdownDocument(parsing: "One\n$$x$$\nTwo")).map(\.source) == ["$$x$$"])
    }

    // MARK: Streaming
    @Test("Code is complete as soon as its fence is closed", arguments: [
        ("```a\n1", false), ("```a\n1\n", false), ("```a\n1\n``", false), ("```a\n1\n```", true), ("```a\n1\n```\n", true),
        ("````a\n1\n```", false), ("~~~a\n1\n~~~", true), ("> ```a\n> 1\n> ```", true), ("- ```a\n  1\n  ```", true),
        ("```a", false), ("```a\n1\n```\n\nText", true),
    ])
    func codeIsCompleteWhenItIsClosed(source: String, isComplete: Bool) {
        #expect(completeness(.codeBlock, whileReceiving: source) == [isComplete])
        #expect(found(.codeBlock, in: MarkdownDocument(parsing: source)).allSatisfy { $0.isComplete })
    }

    @Test("A table can grow until something else follows, and a formula until it is closed")
    func otherBlocksAreCompleteWhenTheyAreClosed() {
        let table = "| a |\n|---|\n| 1 |"
        #expect(completeness(.table, whileReceiving: table) == [false])
        #expect(completeness(.table, whileReceiving: table + "\n\n") == [false])
        #expect(completeness(.table, whileReceiving: table + "\n\nText") == [true])
        #expect(completeness(.table, whileReceiving: "- a\n\n  | a |\n  |---|\n  | 1 |\n\n  Text") == [true])
        // The note is shown below the table, but it was received before.
        #expect(completeness(.table, whileReceiving: "Text[^1]\n\n[^1]: Note\n\n" + table) == [false])
        #expect(completeness(.table, whileReceiving: "Text[^1]\n\n" + table + "\n\n[^1]: Note") == [true])
        #expect(completeness(.math, whileReceiving: "$$\nx + ") == [false])
        #expect(completeness(.math, whileReceiving: "$$\nx + y\n$$") == [true])
        #expect(completeness(.image, whileReceiving: "![A cat](cat.png)") == [true])
    }

    @Test("HTML is complete when nothing can follow", arguments: [
        ("<!-- a", false), ("<!-- a\n\nb -->", true), ("<?php a", false), ("<?php a ?>", true), ("<!DOCTYPE html>", true),
        ("<![CDATA[ > ", false), ("<![CDATA[ > ]]>", true), ("<Script>\n\n1", false), ("<Script>\n\n1\n</SCRIPT>", true),
        ("<pre\n>", false), ("<div>\n</div>", false), ("<div>\n</div>\n\nText", true), ("<video></video>", false),
        ("<video></video>\n\nText", true),
    ])
    func htmlIsCompleteWhenNothingCanFollow(source: String, isComplete: Bool) {
        #expect(completeness(.html, whileReceiving: source) == [isComplete])
        #expect(found(.html, in: MarkdownDocument(parsing: source)).map(\.isComplete) == [true])
    }

    @Test("HTML stays the same block while its end is received")
    func htmlStaysABlockWhileItGrows() {
        let source = "<video src=\"a.mp4\"> </video>\n<i></i>"
        var parser = MarkdownIncrementalParser()
        var contents: [String] = []
        for character in "Text\n\n" + source {
            parser.append(String(character))
            let document = parser.provisionalDocument
            let blocks = document.customBlocks(of: [.html(element: "video")])
            #expect(contents.isEmpty || blocks.count == 1)
            contents += blocks.compactMap { document.content(of: $0, as: .html(element: "video"))?.content }
        }
        #expect(contents.first == "<video src=\"a.mp4\">" && contents.last == source)
        // A space at the end is hidden together with the beginning of the next tag.
        let visible = contents.map { $0.trimmingCharacters(in: .whitespaces) }
        #expect(zip(visible, visible.dropFirst()).allSatisfy { $1.hasPrefix($0) })
    }

    @Test("Everything is complete when the message is, even without a closing fence")
    func everythingIsCompleteAtTheEnd() {
        var parser = MarkdownIncrementalParser()
        parser.append("```a\n1")
        #expect(found(.codeBlock, in: parser.provisionalDocument).map(\.isComplete) == [false])
        parser.finish()
        #expect(found(.codeBlock, in: parser.document).map(\.isComplete) == [true])
    }
}
