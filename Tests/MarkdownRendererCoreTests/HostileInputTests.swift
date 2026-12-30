import Foundation
import Testing
@testable import MarkdownRendererCore

struct HostileInputTests {
    // MARK: - Private Properties
    private static let patterns = [
        "*", "*a ", "**a ", "_a ", "~~a ", "*a_b ", "`", "`a ", "a``b`", "[", "[a", "![", "![a", "[a](", "[a](b ", "[a][", "]",
        "[^a]",
        "[]",
        "$a ", "$a$b", "$$ ", "$$a\n", "\\(", "\\( ", "\\[a ", "\\(a\n\n", "\\", "<", "<a ", "<a>", "<!--", "<b>", "<b>a",
        "a</b>",
        "<b><i>a</b>", "<br>", " <br> ", "<br", "<kbd><b>a</kbd>", "<u>**a</u>", "&", "&amp;", "|",
        "|a",
        "|a|b\n", "| a |\n|---|\n",
        "> ", "- ", "1. ", "- a\n", "#", "# a\n", "\n", "\r", "    a\n", "```\n", "~~~a\n", "$$\n", "[a]: b\n", "[^a]: b\n",
        "[a]\n\n",
        "https://a.b", "a@b.c ", "www.",
        "\u{0}", "\u{1}\u{2}", "\u{FFFC}", "e\u{301}", "👩‍👩‍👧", "a*b`c[d$e\\(f~~", "=\n", "-\n", "a\n-\n",
    ]

    // MARK: - Methods
    @Test("Finishes quickly with 100 KB of repeated delimiters", arguments: patterns)
    func finishesQuicklyWithRepeatedDelimiters(pattern: String) {
        let source = String(repeating: pattern, count: 100_000 / pattern.utf8.count)
        let duration = ContinuousClock().measure {
            var parser = MarkdownIncrementalParser()
            parser.append(source)
            parser.append("a")
            let document = parser.provisionalDocument
            _ = document.plainText(in: NSRange(location: 0, length: document.text.utf16.count))
        }
        // This takes a few milliseconds, but would take minutes with quadratic effort.
        #expect(duration < .seconds(30))
    }

    @Test(
        "Deep nesting that never ends can be streamed",
        arguments: ["> ", "- ", "* a\n  ", "**a ", "[a", "$$ \\(", "<b>a", "<b>*a"],
    )
    func deepNestingThatNeverEndsCanBeStreamed(pattern: String) {
        var parser = MarkdownIncrementalParser()
        for _ in 0 ..< 500 {
            parser.append(pattern)
            _ = parser.provisionalDocument
        }
        parser.append("a")
        #expect(parser.document == MarkdownDocument(parsing: parser.source))
    }

    @Test(
        "A paragraph with thousands of images or formulas shows most of them as text",
        arguments: ["![cat](cat.png) ", "$x^2$ ", "[![cat](cat.png)](a) "],
    )
    func aParagraphWithThousandsOfImagesOrFormulasShowsMostOfThemAsText(pattern: String) {
        let paragraph = String(repeating: pattern, count: 5000)
        let document = MarkdownDocument(parsing: "\(paragraph)\n\n\(paragraph)")
        #expect(document.segments.count == 2)
        for segment in document.segments {
            let text = (document.text as NSString).substring(with: segment.textRange)
            #expect(text.count { $0 == "\u{FFFC}" } == 1000)
            #expect(text.hasSuffix(pattern.hasPrefix("$") ? "x^2 x^2" : "cat cat"))
        }
        // The source is known at least for the whole paragraph.
        #expect(document.sourceRange(forTextRange: NSRange(location: 3000, length: 1)) == document.blocks[0].sourceRange)

        var parser = MarkdownIncrementalParser()
        for _ in 0 ..< 10 { parser.append(String(repeating: pattern, count: 500)) }
        #expect(parser.document == MarkdownDocument(parsing: paragraph))
    }
}
