import Foundation
import Testing
@testable import MarkdownRendererCore

struct MathTests {
    @Test("Recognizes all delimiters within text", arguments: [
        ("$x$", "x"),
        ("\\(x\\)", "x"),
        ("$a_1 * b_1 * c$", "a_1 * b_1 * c"),
        ("$\\frac{a}{b} \\\\ \\$ <b> & [c](d)$", "\\frac{a}{b} \\\\ \\$ <b> & [c](d)"),
        ("$a\nb$", "a\nb"),
    ])
    func recognizesAllDelimitersWithinText(formula: String, latex: String) {
        #expect(inlines("Text \(formula) *more*") == [.text("Text "), .math(latex), .text(" "), .emphasis([.text("more")])])
    }

    @Test("Keeps display formulas apart from others", arguments: ["$$x$$", "\\[x\\]"])
    func keepsDisplayFormulasApartFromOthers(formula: String) {
        #expect(inlines("Text \(formula) $y$") == [.text("Text "), .displayMath("x"), .text(" "), .math("y")])
        let document = MarkdownDocument(parsing: "Text \(formula) $y$")
        #expect(document.segments.count == 1)
        #expect(document.plainText(in: NSRange(location: 0, length: 8)) == "Text $$x$$ $y$")
    }

    @Test("A display formula on its own line is shown separately", arguments: [
        ("Text:\n$$\nx\n$$\nMore", ["Text:", nil, "More"]),
        ("Text:  \n\\[x\\]", ["Text:", nil]),
        ("$$x$$\nMore\ntext", [nil, "More text"]),
        ("$$x$$\n$$y$$", [nil, nil]),
        ("Text $$x$$\nMore", ["Text \u{FFFC} More"]),
        ("$$x$$, where\nMore", ["\u{FFFC}, where More"]),
        ("Text\n$x$\nMore", ["Text \u{FFFC} More"]),
    ] as [(String, [String?])])
    func aDisplayFormulaOnItsOwnLineIsShownSeparately(source: String, texts: [String?]) {
        let document = MarkdownDocument(parsing: source)
        #expect(document.blocks.count == 1)
        #expect(document.segments.map { segment in
            if case let .paragraph(inlines) = segment.content { inlines.renderedText } else { nil }
        } == texts)
        #expect(document.segments.map(\.id.part) == Array(texts.indices))
        // The segments cover the whole text and are separated by one character each.
        let ends = document.segments.map { NSMaxRange($0.textRange) }
        #expect(document.segments.map(\.textRange.location) == [0] + ends.dropLast().map { $0 + 1 })
        #expect(ends.last == document.text.utf16.count)
    }

    @Test("A separate formula keeps its list item, its source and its delimiters")
    func aSeparateFormulaKeepsItsListItemItsSourceAndItsDelimiters() {
        let source = "- Text:\n  $$x$$\n  More\n- Next"
        let document = MarkdownDocument(parsing: source)
        #expect(document.text == "Text:\n\u{FFFC}\nMore\nNext")
        let markers = document.segments.map { segment in
            if case .listItem(_, _?, _) = segment.containers.first { true } else { false }
        }
        #expect(markers == [true, false, false, true])
        #expect(document.plainText(in: NSRange(location: 0, length: 17)) == "- Text:\n    $$x$$\n    More\n- Next")
        #expect(document.sourceRange(forTextRange: NSRange(location: 6, length: 1)) == 10 ..< 15)
        #expect(document.sourceRange(forTextRange: NSRange(location: 8, length: 4)) == 18 ..< 22)
        #expect(document.textRange(forSourceRange: 18 ..< 22) == NSRange(location: 8, length: 4))
    }

    @Test("Leaves text alone that only looks like a formula", arguments: [
        "$5 and $10", "It costs 5$ or 10$.", "$ x$", "$x $", "a$b$", "$", "$$", "$$ $$", "$x$5", "\\(x", "x\\)", "$x", "$$$x$$$",
    ])
    func leavesTextAloneThatOnlyLooksLikeAFormula(source: String) {
        let expected = source.replacing("\\(", with: "(").replacing("\\)", with: ")")
        #expect(inlines(source) == [.text(expected)])
    }

    @Test("Respects escapes, code, URLs and link definitions")
    func respectsEscapesCodeURLsAndLinkDefinitions() {
        #expect(inlines("\\$x$ and `$y$`") == [.text("$x$ and "), .code("$y$")])
        #expect(inlines("`$` x $") == [.code("$"), .text(" x $")])
        #expect(inlines("$a `b$ c`") == [.text("$a "), .code("b$ c")])
        #expect(kinds("```\n$x$\n```\n\n    $y$") == [
            .codeBlock(MarkdownCodeBlock(language: nil, code: "$x$")),
            .codeBlock(MarkdownCodeBlock(language: nil, code: "$y$")),
        ])
        #expect(inlines("[a](b?$c$) $d$") == [
            .link(MarkdownLink(destination: "b?$c$", title: nil, content: [.text("a")])), .text(" "), .math("d"),
        ])
        #expect(inlines("[a]\n\n[a]: /b?$c$") == [.link(MarkdownLink(destination: "/b?$c$", title: nil, content: [.text("a")]))])
    }

    @Test("Turns a display formula that stands alone into a block", arguments: [
        "$$x$$", "\\[x\\]", "$$\nx\n$$", "\\[\nx\n\\]", "  $$ x $$  ",
    ])
    func turnsADisplayFormulaThatStandsAloneIntoABlock(source: String) {
        #expect(kinds(source) == [.math("x")])
    }

    @Test("Keeps other formulas in their paragraph")
    func keepsOtherFormulasInTheirParagraph() {
        #expect(kinds("$x$") == [.paragraph([.math("x")])])
        #expect(kinds("a\n$$\nx\n$$") == [.paragraph([.text("a"), .softBreak, .displayMath("x")])])
        #expect(kinds("# $x$") == [.heading(MarkdownHeading(level: 1, content: [.math("x")]))])
    }

    @Test("Display formulas can contain blank lines and Markdown syntax")
    func displayFormulasCanContainBlankLinesAndMarkdownSyntax() {
        #expect(kinds("$$\na\n\n- b\n> c\n=\n$$\n\nd") == [.math("a\n\n- b\n> c\n="), .paragraph([.text("d")])])
    }

    @Test("Removes the prefixes of lists and quotes from formulas")
    func removesThePrefixesOfListsAndQuotesFromFormulas() {
        let quote = MarkdownDocument(parsing: "> $$\n> a\n>\n> b\n> $$")
        #expect(quote.segments.map(\.content) == [.math("a\n\nb")])
        let list = MarkdownDocument(parsing: "- $$\n  a\n\n  b\n  $$\n- c")
        #expect(list.segments.map(\.content) == [.math("a\n\nb"), .paragraph([.text("c")])])
        #expect(list.blocks.count == 1)
    }

    @Test("A formula ends with its list, quote or section")
    func aFormulaEndsWithItsListQuoteOrSection() {
        #expect(MarkdownDocument(parsing: "- $$ a\n\nb $$ c").text == "$$ a\nb $$ c")
        #expect(MarkdownDocument(parsing: "$$ a\n\n# b\n\nc $$").text == "$$ a\nb\nc $$")
    }

    @Test("Formulas in tables may contain pipes")
    func formulasInTablesMayContainPipes() throws {
        let block = try #require(kinds("| a | b |\n|---|---|\n| $|x|$ | c |").first)
        guard case let .table(table) = block else {
            Issue.record("Expected a table")
            return
        }
        #expect(table.rows == [[[.math("|x|")], [.text("c")]]])
    }

    @Test("Formulas are text if the option is off")
    func formulasAreTextIfTheOptionIsOff() {
        let options = MarkdownParsingOptions(parsesMath: false)
        #expect(MarkdownDocument(parsing: "$x$ \\(y\\)", options: options).text == "$x$ (y)")
    }

    @Test("Control characters of the source never look like a hidden formula")
    func controlCharactersOfTheSourceNeverLookLikeAHiddenFormula() {
        #expect(inlines("a\u{1}x\u{2} \u{0}$\u{1}$") == [.text("a\u{FFFD}x\u{FFFD} \u{FFFD}"), .math("\u{FFFD}")])
    }

    @Test("Source ranges are not affected by formulas")
    func sourceRangesAreNotAffectedByFormulas() {
        let document = MarkdownDocument(parsing: "$$\nä\n$$\n\n$x$ b\n\nc")
        #expect(document.blocks.map(\.sourceRange) == [0 ..< 8, 10 ..< 15, 17 ..< 18])
    }

    private func kinds(_ source: String) -> [MarkdownBlock.Kind] {
        MarkdownDocument(parsing: source).blocks.map(\.kind)
    }

    private func inlines(_ source: String) -> [MarkdownInline]? {
        guard case let .paragraph(inlines) = kinds(source).first else { return nil }
        return inlines
    }
}
