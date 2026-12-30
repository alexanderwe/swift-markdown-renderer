import Foundation
import Testing
@testable import MarkdownRendererCore

struct CopyTextTests {
    @Test("Replaces images and formulas by readable text")
    func replacesImagesAndFormulasByReadableText() {
        #expect(copyAll("A ![cat](c.png) and $x^2$ in **bold**\\\nnext") == "A cat and $x^2$ in bold\nnext")
        #expect(copyAll("$$\nx\n$$\n\nText[^1]\n\n[^1]: Note") == "$$x$$\nText1\n1. Note")
    }

    @Test("Adds markers and indentation to lists")
    func addsMarkersAndIndentationToLists() {
        let source = """
        - One

          More
        - Two
          1. Three
             ```
             a
             b
             ```
          2. Four
        - [x] Done
        - [ ] Open
        -
        """
        #expect(copyAll(source) == """
        - One
            More
        - Two
            1. Three
                a
                b
            2. Four
        - [x] Done
        - [ ] Open
        - 
        """)
    }

    @Test("Separates table cells with tabs")
    func separatesTableCellsWithTabs() {
        #expect(copyAll("| a | b |\n|---|---|\n| $c$ | **d** |") == "a\tb\n$c$\td")
        #expect(copyAll("| a<br>b | c |\n|---|---|\n| d | H<sub>2</sub>O |") == "a b\tc\nd\tH2O")
    }

    @Test("Copies a part of the text")
    func copiesAPartOfTheText() {
        let document = MarkdownDocument(parsing: "First **bold**\n\n- item one\n- item two\n\n| a | b |\n|---|---|\n| c | d |")
        #expect(copy("st bo", of: document) == "st bo")
        #expect(copy("item one", of: document) == "item one")
        #expect(copy("bold\nitem", of: document) == "bold\n- item")
        #expect(copy("one\nitem two", of: document) == "one\n- item two")
        #expect(copy("item one\nitem", of: document) == "- item one\n- item")
        #expect(copy("two\na\tb\nc", of: document) == "two\na\tb\nc")
    }

    @Test("Never splits a character")
    func neverSplitsACharacter() {
        let document = MarkdownDocument(parsing: "a👩‍🚀b e\u{301}")
        #expect(document.plainText(in: NSRange(location: 0, length: 6)) == "a👩‍🚀")
        #expect(document.plainText(in: NSRange(location: 7, length: 2)) == " e")
    }

    @Test("Ignores ranges outside of the text", arguments: [
        NSRange(location: 10, length: 5), NSRange(location: NSNotFound, length: 0), NSRange(location: 1, length: 0),
    ])
    func ignoresRangesOutsideOfTheText(range: NSRange) {
        #expect(MarkdownDocument(parsing: "abc").plainText(in: range).isEmpty)
        #expect(MarkdownDocument(parsing: "").plainText(in: range).isEmpty)
    }

    private func copyAll(_ source: String) -> String {
        let document = MarkdownDocument(parsing: source)
        return document.plainText(in: NSRange(location: 0, length: document.text.utf16.count))
    }

    private func copy(_ text: String, of document: MarkdownDocument) -> String {
        document.plainText(in: (document.text as NSString).range(of: text))
    }
}
