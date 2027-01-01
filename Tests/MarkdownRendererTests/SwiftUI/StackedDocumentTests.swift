// The views for watchOS are only part of other platforms in debug builds.
#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Tests what the view for watchOS shows. Debug builds of the other platforms contain it as well.
@MainActor
struct StackedDocumentTests {
    private func rows(_ source: String, isRightToLeft: Bool = false) -> [StackedRow] {
        StackedRow.rows(
            for: MarkdownDocument(parsing: source).segments,
            theme: .default,
            fontSize: 16,
            isRightToLeft: isRightToLeft,
        )
    }

    /// Returns the text of the first paragraph.
    private func text(_ source: String, theme: MarkdownTheme = .default) throws -> AttributedString {
        let content = MarkdownDocument(parsing: source).segments.first?.content
        let inlines: [MarkdownInline]? = if case let .paragraph(inlines) = content { inlines } else { nil }
        return try AttributedString(#require(inlines), font: .body, theme: theme)
    }

    private func run(_ text: String, in string: AttributedString) throws -> AttributedString.Runs.Run {
        let range = try #require(string.range(of: text))
        return try #require(string[range].runs.first.flatMap { slice in
            string.runs.first { $0.range.contains(slice.range.lowerBound) }
        })
    }

    // MARK: Arrangement
    @Test("The parts of a list item have the same indentation, but only the first one has the marker")
    func thePartsOfAListItemHaveTheSameIndentation() {
        let rows = rows("Text\n\n1. One\n\n   More\n\n   - Nested\n2. Two")
        #expect(rows.map(\.indentation) == [
            0,
            rows[1].indentation,
            rows[1].indentation,
            rows[3].indentation,
            rows[1].indentation,
        ])
        #expect(rows[1].indentation > 0 && rows[3].indentation > rows[1].indentation)
        #expect(rows.map(\.markers.count) == [0, 1, 0, 1, 1])
        #expect(rows[4].markers.first?.marker == .number(2))
        #expect(rows[4].markers.first?.trailing == rows[4].indentation)
    }

    @Test("Large numbers get more space than small ones")
    func largeNumbersGetMoreSpace() {
        #expect(rows("10000. Item")[0].indentation > rows("1. Item")[0].indentation)
        #expect(rows("9. Item\n10. Item").map(\.indentation) == rows("1. Item\n2. Item").map(\.indentation))
    }

    @Test("The bar of a quote has no gaps, and two quotes have two bars")
    func theBarOfAQuoteHasNoGaps() {
        let rows = rows("> One\n>\n> > Two\n\nText\n\n> Three")
        #expect(rows.map { $0.quoteBars.map(\.isContinued) } == [[false], [true, false], [], [false]])
        #expect(rows.map(\.isQuoted) == [true, true, false, true])
        #expect(rows[1].quoteBars[1].leading == MarkdownTheme.default.blockQuote.indentation)
    }

    @Test("Items of a tight list are closer to each other than paragraphs, and nothing is above the first row")
    func itemsOfATightListAreCloser() {
        let rows = rows("- One\n- Two\n\nText\n\n# Heading")
        let theme = MarkdownTheme.default
        #expect(rows.map(\.spacing) == [
            0, theme.list.itemSpacing, theme.blockSpacing, theme.blockSpacing + theme.headings.spacingBefore,
        ])
    }

    @Test("The text decides about the direction, and the environment if there is no text")
    func theTextDecidesAboutTheDirection() {
        #expect(rows("مرحبا بالعالم\n\nHello world").map(\.isRightToLeft) == [true, false])
        #expect(rows("مرحبا بالعالم\n\nHello world", isRightToLeft: true).map(\.isRightToLeft) == [true, false])
        #expect(rows("123", isRightToLeft: true).map(\.isRightToLeft) == [true])
    }

    @Test("A long table is one row, so its columns are aligned")
    func aLongTableIsOneRow() throws {
        let source = "Text\n\n\(TestTables.generated(rows: 100))\n\n- \(TestTables.small.replacing("\n", with: "\n  "))"
        let rows = rows(source)
        #expect(rows.count == 3 && rows[2].markers.count == 1)
        let table: MarkdownSegment.TableChunk? = if case let .table(table) = rows[1].segment.content { table } else { nil }
        let all = try #require(table)
        #expect(all.rows.count == 101 && all.isFirst && all.isLast)
        #expect(all.rows[100][0] == [.text("Delta and more 99")])
    }

    // MARK: Text
    @Test("Emphasis can be combined")
    func emphasisCanBeCombined() throws {
        let text = try text("One **two *three*** ~~four~~")
        #expect(String(text.characters) == "One two three four")
        #expect(try run("One", in: text).inlinePresentationIntent == nil)
        #expect(try run("two", in: text).inlinePresentationIntent == .stronglyEmphasized)
        #expect(try run("three", in: text).inlinePresentationIntent == [.stronglyEmphasized, .emphasized])
        #expect(try run("four", in: text).swiftUI.strikethroughStyle == .single)
    }

    @Test("Links keep their destination and only have a color if the theme has one")
    func linksKeepTheirDestination() throws {
        let link = try run("link", in: text("A [**link**](https://example.com/a?b=c)"))
        #expect(link.link == URL(string: "https://example.com/a?b=c"))
        #expect(link.swiftUI.foregroundColor == nil)
        var theme = MarkdownTheme()
        theme.text.linkColor = .pink
        #expect(try run("link", in: text("A [link](https://example.com)", theme: theme)).swiftUI.foregroundColor == .pink)
    }

    @Test("Links do nothing until the app allows them, and only the allowed ones reach its action")
    func linksDoNothingUntilTheAppAllowsThem() throws {
        var opened: [URL] = []
        let action = OpenURLAction { url in
            opened.append(url)
            return .handled
        }
        let (file, page) = try (#require(URL(string: "file:///a.txt")), #require(URL(string: "https://example.com")))
        action.asking(nil)(page)
        #expect(opened.isEmpty)
        let permission = MarkdownLinkPermission()
        permission.allows = { $0.scheme == "https" }
        action.asking(permission)(page)
        action.asking(permission)(file)
        #expect(opened == [page])
    }

    @Test("Every part of a long code block knows the whole code")
    func partsKnowTheWholeCode() {
        let code = (0 ..< 100).map(String.init).joined(separator: "\n")
        let rows = rows("```\na\n```\n\n```swift\n\(code)\n```\n\nText")
        #expect(rows.map { $0.code?.text } == [nil, code, code, nil])
    }

    @Test("Code gets the colors of its parts")
    func highlightsCode() async throws {
        let highlighter = StubHighlighter()
        let source = "```swift\nlet a = \"👩‍👩‍👧\"\n```"
        let key = try SyntaxStore.Key(code: #require(rows(source)[0].code), highlighter: highlighter)
        let store = SyntaxStore()
        let highlighted = try #require(await store.highlightedCode(for: key))
        let text = AttributedString(code: key.code.text, tokens: highlighted.tokens[0], colors: .standard)
        let colors = MarkdownSyntaxColors.standard
        #expect(try run("let", in: text).swiftUI.foregroundColor == colors.keyword)
        #expect(try run("\"👩‍👩‍👧\"", in: text).swiftUI.foregroundColor == colors.string)
        #expect(try run(" a = ", in: text).swiftUI.foregroundColor == nil)
        #expect(await store.highlightedCode(for: key) != nil && highlighter.codes.count == 1)
        #if !os(watchOS)
        // The view asks for the colors on its own. There is no window for it in the tests on watchOS.
        let host = HostedView(StackedDocument(document: MarkdownDocument(parsing: source)).markdownSyntaxHighlighter(highlighter))
        while highlighter.codes.count == 1 { try await Task.sleep(for: .milliseconds(1)) }
        withExtendedLifetime(host) {}
        #endif
    }

    @Test("A view that disappears does not wait for the colors any longer")
    func cancelsHighlighting() async throws {
        let highlighter = StubHighlighter(isBlocked: true)
        let key = try SyntaxStore.Key(code: #require(rows("```swift\nlet a\n```")[0].code), highlighter: highlighter)
        let store = SyntaxStore()
        let task = Task { await store.highlightedCode(for: key) }
        while highlighter.codes.isEmpty { try await Task.sleep(for: .milliseconds(1)) }
        task.cancel()
        #expect(await task.value == nil)
        highlighter.unblock()
    }

    @Test("Code has the colors of the theme, also within a link")
    func codeHasTheColorsOfTheTheme() throws {
        var theme = MarkdownTheme()
        theme.inlineCode.color = .purple
        theme.inlineCode.background = .yellow
        for source in ["Use `code`", "Use [`code`](https://example.com)"] {
            let code = try run("code", in: text(source, theme: theme))
            #expect(code.swiftUI.foregroundColor == .purple && code.swiftUI.backgroundColor == .yellow)
            #expect(code.swiftUI.font != nil)
        }
    }

    @Test("Images and formulas are shown as text", arguments: [
        ("![A cat](https://example.com/cat.png)", "A cat"),
        ("![](https://example.com/cat.png \"Title\")", "Title"),
        ("![](https://example.com/cat.png)", "cat.png"),
        ("Sum $x^2$", "Sum x^2"),
        ("One  \ntwo\nthree", "One\ntwo three"),
        ("A<br>B", "A\nB"),
        ("A<x>B", "A<x>B"),
    ])
    func imagesAndFormulasAreShownAsText(source: String, expected: String) throws {
        #expect(try String(text(source).characters) == expected)
    }

    // MARK: Size
    @Test("Every document fits the width of a watch", arguments: TestDocuments.all)
    func everyDocumentFitsTheWidthOfAWatch(source: String) {
        let document = MarkdownDocument(parsing: source)
        let renderer = ImageRenderer(content: StackedDocument(document: document))
        renderer.proposedSize = ProposedViewSize(width: 180, height: nil)
        var size = CGSize.zero
        renderer.render { renderedSize, _ in size = renderedSize }
        #expect(size.width <= 180)
        #expect(size.height > 0 || document.blocks.isEmpty)
    }

    @Test("A short message is only as wide as its text")
    func aShortMessageIsOnlyAsWideAsItsText() {
        let renderer = ImageRenderer(content: StackedDocument(document: MarkdownDocument(parsing: "Hello")))
        renderer.proposedSize = ProposedViewSize(width: 180, height: nil)
        var size = CGSize.zero
        renderer.render { renderedSize, _ in size = renderedSize }
        #expect(size.width > 20 && size.width < 80)
    }

    private func size(ofTable source: String, layout: MarkdownTableLayout, width: CGFloat) -> CGSize {
        let document = StackedDocument(document: MarkdownDocument(parsing: source)).markdownTableLayout(layout)
        let renderer = ImageRenderer(content: document.markdownTableStyle(.grid).font(.system(size: 17)))
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        var size = CGSize.zero
        renderer.render { renderedSize, _ in size = renderedSize }
        return size
    }

    @Test("A table that fits is only as wide as its text, and its words stay whole")
    func aTableThatFitsIsOnlyAsWideAsItsText() {
        let source = "| A | A longer title |\n|---|---|\n| b | c |"
        let natural = size(ofTable: source, layout: .wraps, width: 1000)
        #expect(natural.width < 250)
        // All columns would have to be as wide as the longest one if they shared the space equally.
        #expect(size(ofTable: source, layout: .wraps, width: natural.width) == natural)
        let wrapped = size(ofTable: source, layout: .wraps, width: natural.width - 20)
        #expect(wrapped.width <= natural.width - 20 && wrapped.height > natural.height)
        #expect(size(ofTable: source, layout: .scrolls, width: natural.width - 20).height == natural.height)
    }

    @Test("The longest word limits how narrow a column gets", arguments: [
        ("", 1), ("word", 1), ("a word and another", 1.2 * 7 / 18), ("one\ntwo words", 1.2 * 5 / 9),
    ] as [(String, CGFloat)])
    func theLongestWordLimitsHowNarrowAColumnGets(text: String, expected: CGFloat) {
        #expect(text.shareOfLongestWord == expected)
    }
}
#endif
