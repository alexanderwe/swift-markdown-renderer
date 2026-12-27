import Testing
@testable import MarkdownCore

struct MathTests {
    @Test("Recognizes all delimiters within text", arguments: [
        ("$x$", "x"),
        ("$$x$$", "x"),
        ("\\(x\\)", "x"),
        ("\\[x\\]", "x"),
        ("$a_1 * b_1 * c$", "a_1 * b_1 * c"),
        ("$\\frac{a}{b} \\\\ \\$ <b> & [c](d)$", "\\frac{a}{b} \\\\ \\$ <b> & [c](d)"),
        ("$a\nb$", "a\nb"),
    ])
    func recognizesAllDelimitersWithinText(formula: String, latex: String) {
        #expect(inlines("Text \(formula) *more*") == [.text("Text "), .math(latex), .text(" "), .emphasis([.text("more")])])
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
        #expect(kinds("a\n$$\nx\n$$") == [.paragraph([.text("a"), .softBreak, .math("x")])])
        #expect(kinds("# $x$") == [.heading(level: 1, [.math("x")])])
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
