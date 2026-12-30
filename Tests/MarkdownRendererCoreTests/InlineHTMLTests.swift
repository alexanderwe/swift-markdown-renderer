import Foundation
import Testing
@testable import MarkdownRendererCore

struct InlineHTMLTests {
    // MARK: - Methods
    private func inlines(_ source: String, options: MarkdownParsingOptions = MarkdownParsingOptions()) -> [MarkdownInline]? {
        guard case let .paragraph(inlines) = MarkdownDocument(parsing: source, options: options).blocks.first?.kind else {
            return nil
        }
        return inlines
    }

    @Test("Tags become the elements they stand for", arguments: [
        ("H<sub>2</sub>O", [.text("H"), .subscript([.text("2")]), .text("O")]),
        ("x<sup>2</sup>", [.text("x"), .superscript([.text("2")])]),
        ("<u>a</u> <ins>b</ins>", [.underline([.text("a")]), .text(" "), .underline([.text("b")])]),
        ("<b>a</b><strong>b</strong>", [.strong([.text("a")]), .strong([.text("b")])]),
        ("<i>a</i><em>b</em>", [.emphasis([.text("a")]), .emphasis([.text("b")])]),
        ("<s>a</s><del>b</del><strike>c</strike>", [
            .strikethrough([.text("a")]), .strikethrough([.text("b")]), .strikethrough([.text("c")]),
        ]),
        ("<kbd>Cmd</kbd>", [.keyboardInput("Cmd")]),
        ("<SUP class=\"a\">1</Sup>", [.superscript([.text("1")])]),
    ] as [(String, [MarkdownInline])])
    func tagsBecomeTheElementsTheyStandFor(source: String, expected: [MarkdownInline]) {
        #expect(inlines(source) == expected)
    }

    @Test("Elements can be nested in each other and in Markdown", arguments: [
        ("<u>**a** b</u>", [.underline([.strong([.text("a")]), .text(" b")])]),
        ("**<u>a</u>**", [.strong([.underline([.text("a")])])]),
        ("x<sup>y<sup>2</sup></sup>", [.text("x"), .superscript([.text("y"), .superscript([.text("2")])])]),
        ("<b>a<b>b</b></b>", [.strong([.text("a"), .strong([.text("b")])])]),
        ("<kbd><kbd>A</kbd>+<kbd>B</kbd></kbd>", [.keyboardInput("A"), .text("+"), .keyboardInput("B")]),
        ("[<u>a</u>](b)", [.link(MarkdownLink(destination: "b", title: nil, content: [.underline([.text("a")])]))]),
    ] as [(String, [MarkdownInline])])
    func elementsCanBeNested(source: String, expected: [MarkdownInline]) {
        #expect(inlines(source) == expected)
    }

    @Test("Everything else stays text", arguments: [
        "a <sub>b", "a</sub> b", "a <span>b</span>", "a <subs>b</subs>", "a <!-- <b> --> b", "a <b>b</strong>", "a </br> b",
        "a <b></b> c",
    ])
    func everythingElseStaysText(source: String) {
        #expect(MarkdownDocument(parsing: source).text == source)
    }

    @Test("Tags that cross each other or Markdown are not matched", arguments: [
        ("<b>a <i>b</b> c</i>", "a <i>b c</i>"), ("**<u>a**</u>", "<u>a</u>"), ("`<b>a</b>`", "<b>a</b>"),
        ("\\<b>a</b>", "<b>a</b>"),
    ])
    func tagsThatCrossEachOtherAreNotMatched(source: String, expected: String) {
        #expect(MarkdownDocument(parsing: source).text == expected)
    }

    @Test("Line breaks have no spaces next to them", arguments: [
        ("a<br>b", "a|b"), ("a <br/> b", "a|b"), ("a<BR />\nb", "a|b"), ("a\n<br>\nb", "a|b"), ("a<br><br>b", "a||b"),
        ("a <br> **b**", "a|b"), ("a<br>", "a"), ("a<br>\n", "a"), ("a <br> <br> ", "a|"), ("**a**<br> $x$", "a|\u{FFFC}"),
        ("# a<br>b", "a|b"), ("- a<br>b<br>", "a|b"), ("| a<br> b |\n|---|", "a|b"), ("| <br> |\n|---|", ""),
    ])
    func lineBreaksHaveNoSpacesNextToThem(source: String, expected: String) {
        #expect(MarkdownDocument(parsing: source).text.replacing(MarkdownInline.lineSeparator, with: "|") == expected)
    }

    @Test("Line breaks between paragraphs are an empty line", arguments: ["<br>", "<br/>  ", "  <br>\n<br />"])
    func lineBreaksBetweenParagraphsAreAnEmptyLine(lineBreak: String) {
        let document = MarkdownDocument(parsing: "a\n\n\(lineBreak)\n\nb")
        #expect(document.blocks.map(\.kind) == [.paragraph([.text("a")]), .paragraph([]), .paragraph([.text("b")])])
        #expect(document.text == "a\n\nb")
        #expect(MarkdownDocument(parsing: "<br>\ntext").blocks.first?.kind == .html("<br>\ntext"))
    }

    @Test("A formula behind a line break stands on its own")
    func aFormulaBehindALineBreakStandsOnItsOwn() {
        let document = MarkdownDocument(parsing: "Sum:<br>$$x$$<br>Text")
        #expect(document.segments.map(\.content) == [.paragraph([.text("Sum:")]), .math("x"), .paragraph([.text("Text")])])
    }

    @Test("Tags can be left as text")
    func tagsCanBeLeftAsText() {
        let options = MarkdownParsingOptions(parsesInlineHTML: false)
        for source in ["H<sub>2</sub>O", "a<br>b", "<br>"] {
            #expect(MarkdownDocument(parsing: source, options: options).text == source)
            var parser = MarkdownIncrementalParser(options: options)
            parser.append(source + " <su")
            #expect(parser.provisionalDocument.text == source + " <su")
        }
    }

    @Test("Nesting is limited together with that of Markdown")
    func nestingIsLimitedTogetherWithThatOfMarkdown() {
        func depth(_ inlines: [MarkdownInline]) -> Int {
            inlines.map { inline in
                switch inline {
                case let .strong(children), let .emphasis(children), let .underline(children): depth(children) + 1
                default: 1
                }
            }.max() ?? 0
        }
        let count = 200
        let source = String(repeating: "<u>*a ", count: count) + String(repeating: "b*</u>", count: count)
        #expect(depth(inlines(source) ?? []) <= BlockParser.maximumDepth + 1)
        #expect(depth(inlines(String(repeating: "<u>", count: count) + "a" + String(repeating: "</u>", count: count)) ?? [])
            <= BlockParser.maximumDepth + 1)
        #expect(!MarkdownDocument(parsing: source).sourceRange(forTextRange: NSRange(location: 0, length: 5)).isEmpty)
    }
}
