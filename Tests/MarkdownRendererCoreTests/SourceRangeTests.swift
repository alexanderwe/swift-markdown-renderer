import Foundation
import Testing
@testable import MarkdownRendererCore

struct SourceRangeTests {
    @Test("Finds the source of text", arguments: [
        ("A **bold** word", "bold", "bold"),
        ("A **bold** word", "A bold", "A **bold"),
        ("👩‍👩‍👧 e\u{301} *ü👍🏽* z", "👍🏽", "👍🏽"),
        ("👩‍👩‍👧 e\u{301} *ü👍🏽* z", "e\u{301} ü", "e\u{301} *ü"),
        ("> - a\n>   b **c**\n> - d", "b c\nd", "b **c**\n> - d"),
        ("```swift\nlet a = 1\n  let b = 2\n```", "b = 2", "b = 2"),
        ("| a | b |\n|---|---|\n| `c` | d \\| e |", "d | e", "d \\| e"),
        ("| a | b |\n|---|---|\n| `c` | d \\| e |", "c\td", "c` | d"),
        ("Title\n===\n\n# Other *one* #", "Other one", "Other *one"),
        ("[link *text*](http://a.b/text) text", "text text", "text*](http://a.b/text) text"),
        ("a &amp; b\\* c", "& b*", "&amp; b\\*"),
        ("[x]: /y\n[x] text", "text", "text"),
        ("a\r\nb\r\n\r\nc", "b\nc", "b\r\n\r\nc"),
        ("\u{FEFF}# a\n\nb", "b", "b"),
        ("Text $x^2$ here", " here", " here"),
        ("a[^n] b\n\n[^n]: Note *one*", "Note", "Note"),
        ("<sub>sub</sub> b", "sub", "sub"),
        ("a <br /> \n b **c**<br>d", "a\u{2028}b", "a <br /> \n b"),
        ("a <br /> \n b **c**<br>d", "\u{2028}d", "<br>d"),
        ("| a |\n|---|\n| b \\| <br> <u>c</u> d |", "c d", "c</u> d"),
        ("*a <kbd>b</kbd> &amp;* c", "b &", "b</kbd> &amp;"),
    ])
    func findsTheSourceOfText(source: String, text: String, expected: String) {
        let document = MarkdownDocument(parsing: source)
        let range = document.sourceRange(forTextRange: (document.text as NSString).range(of: text, options: .literal))
        #expect(String(decoding: Array(source.utf8)[range], as: UTF8.self) == expected)
    }

    @Test("HTML ends where it is closed, also after empty lines", arguments: [
        "<!-- a -->", "<!-- a\nb -->", "<!-- a\n\nb -->", "<!-- a\r\n\r\nb -->", "<!-- a\n\nb --> c", "<!-- a\n\nb",
        "<?php\n\na\n?>",
        "<![CDATA[\n\na\n]]>", "<script>\n\na\n</script>", "<pre>\n\n\n</pre>", "<div>\na\n</div>", "<video>\n</video>",
    ])
    func htmlEndsWhereItIsClosed(html: String) {
        func source(_ document: MarkdownDocument, _ block: MarkdownBlock?) -> String? {
            block.map { String(decoding: Array(document.source.utf8)[$0.sourceRange], as: UTF8.self) }
        }
        let alone = MarkdownDocument(parsing: html)
        #expect(source(alone, alone.blocks.first) == html)
        guard html != "<!-- a\n\nb" else { return }
        let document = MarkdownDocument(parsing: "é\n\n\(html)\n\nText")
        #expect(document.blocks.map { source(document, $0) } == ["é", html, "Text"])
        let quoted = html.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).joined(separator: "\n>   ")
        let quote = MarkdownDocument(parsing: "> - \(quoted)\n\nText")
        #expect(source(quote, quote.blocks.first?.children.first?.children.first) == quoted)

        var parser = MarkdownIncrementalParser()
        for character in document.source { parser.append(String(character)) }
        parser.finish()
        #expect(parser.document.blocks.map(\.sourceRange) == document.blocks.map(\.sourceRange))
    }

    @Test("Covers images and formulas as a whole")
    func coversImagesAndFormulasAsAWhole() {
        let source = "a ![b *c*](d) e $x$ f\n\n$$\ny\n$$"
        let document = MarkdownDocument(parsing: source)
        let positions = document.text.utf16.enumerated().filter { $0.element == 0xFFFC }.map(\.offset)
        let sources = positions.map { position in
            let range = document.sourceRange(forTextRange: NSRange(location: position, length: 1))
            #expect(document.textRange(forSourceRange: range) == NSRange(location: position, length: 1))
            return String(decoding: Array(source.utf8)[range], as: UTF8.self)
        }
        #expect(sources == ["![b *c*](d)", "$x$", "$$\ny\n$$"])
    }

    @Test("Finds the text of a source range", arguments: [
        ("A **bold** word", "**bold**", "bold"),
        ("A **bold** word", "ol", "ol"),
        ("👩‍👩‍👧 e\u{301} *ü👍🏽* z", "*ü👍🏽* z", "ü👍🏽 z"),
        ("- a\n- b *c*\n\nd", "b *c*\n\nd", "b c\nd"),
        ("```\na\nb\n```", "```\na\nb\n```", "a\nb"),
        ("| a |\n|---|\n| b |", "| b |", "b"),
        ("a **b** c", "**", ""),
    ])
    func findsTheTextOfASourceRange(source: String, part: String, expected: String) throws {
        let document = MarkdownDocument(parsing: source)
        let range = try #require(source.range(of: part, options: .literal))
        let lower = source.utf8.distance(from: source.startIndex, to: range.lowerBound)
        let textRange = document.textRange(forSourceRange: lower ..< lower + part.utf8.count)
        #expect((document.text as NSString).substring(with: textRange) == expected)
    }

    @Test("Never splits a character")
    func neverSplitsACharacter() {
        let document = MarkdownDocument(parsing: "a👍b")
        #expect(document.sourceRange(forTextRange: NSRange(location: 2, length: 1)) == 1 ..< 5)
        #expect(document.textRange(forSourceRange: 2 ..< 4) == NSRange(location: 1, length: 2))
    }

    @Test("Verbatim runs have the same text as the source")
    func verbatimRunsHaveTheSameTextAsTheSource() {
        for source in TestDocuments.mixed + TestDocuments.short + SpecificationExamples.sources {
            let document = MarkdownDocument(parsing: source)
            let utf8 = Array(source.utf8)
            let utf16 = Array(document.text.utf16)
            var end = 0
            for run in SourceMap(document).runs {
                #expect(run.text.lowerBound >= end && run.text.upperBound <= utf16.count && run.source.upperBound <= utf8.count)
                end = run.text.upperBound
                guard run.isVerbatim else { continue }
                #expect(String(decoding: utf8[run.source], as: UTF8.self) == String(decoding: utf16[run.text], as: UTF16.self))
            }
        }
    }

    @Test("Uses whole blocks where markup was closed provisionally")
    func usesWholeBlocksWhereMarkupWasClosedProvisionally() {
        var parser = MarkdownIncrementalParser()
        parser.append("a *b*\n\nc **d")
        let document = parser.provisionalDocument
        #expect(document.text == "a b\nc d")
        #expect(document.sourceRange(forTextRange: NSRange(location: 2, length: 1)) == 3 ..< 4)
        #expect(document.sourceRange(forTextRange: NSRange(location: 6, length: 1)) == 7 ..< 12)
    }

    @Test("Accepts ranges outside of the document")
    func acceptsRangesOutsideOfTheDocument() {
        for source in ["", "abc", "$$x$$"] {
            let document = MarkdownDocument(parsing: source)
            let length = source.utf8.count
            #expect(document.sourceRange(forTextRange: NSRange(location: 50, length: 5)) == length ..< length)
            #expect(document.sourceRange(forTextRange: NSRange(location: NSNotFound, length: 0)) == length ..< length)
            #expect(document.textRange(forSourceRange: 50 ..< 60) == NSRange(location: document.text.utf16.count, length: 0))
        }
    }
}
