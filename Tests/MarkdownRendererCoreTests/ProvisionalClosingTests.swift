import Testing
@testable import MarkdownRendererCore

struct ProvisionalClosingTests {
    @Test("Closes markup at the end while streaming", arguments: [
        ("a **bold", "a **bold**"),
        ("a **bold*", "a **bold**"),
        ("a **bold ", "a **bold**"),
        ("*it", "*it*"),
        ("***both", "***both***"),
        ("**a *b", "**a *b***"),
        ("a `code", "a `code`"),
        ("a ``co`de`", "a ``co`de``"),
        ("**a `b", "**a `b`**"),
        ("~~old", "~~old~~"),
        ("~~old~", "~~old~~"),
        ("- **item", "- **item**"),
        ("> **quote\n> more", "> **quote\n> more**"),
        ("# **Title", "# **Title**"),
        ("$$\nx^2", "$$\nx^2\n$$"),
        ("$$\nx^2\n$", "$$\nx^2\n$$"),
        ("\\[x\\", "\\[x\\]"),
        ("a \\(x", "a \\(x\\)"),
        ("a $x^2", "a $x^2$"),
        ("a $x", "a $x$"),
        ("a $x + y", "a $x + y$"),
        ("- $$\n  x\n\n  y", "- $$\n  x\n\n  y\n  $$"),
        ("H<sub>2", "H<sub>2</sub>"),
        ("H<sub>2</su", "H<sub>2</sub>"),
        ("**a <U>b", "**a <U>b</U>**"),
        ("<u>**a *b", "<u>**a *b***</u>"),
        ("<u>a <b>b</u> c", "<u>a <b>b</u> c"),
        ("**a <u>b** c", "**a <u>b** c"),
        ("<kbd>`a", "<kbd>`a`</kbd>"),
        ("[<u>a](b) c", "[<u>a](b) c"),
        ("| a |\n|---|\n| b<br>c <sup>d", "| a |\n|---|\n| b<br>c <sup>d</sup> |"),
    ])
    func closesMarkupAtTheEndWhileStreaming(source: String, closed: String) {
        #expect(provisionalDocument(source).hasSameContent(as: MarkdownDocument(parsing: closed)))
    }

    @Test("Hides delimiters without content", arguments: [
        ("a **", "a"), ("a *", "a"), ("a `", "a"), ("a ~~", "a"), ("**", ""), ("a\\", "a"), ("a **b** *", "a **b**"), ("$$", ""),
        (
            "a $$",
            "a",
        ),
        ("a\n\n-", "a"), ("a\n\n*", "a"), ("a\n\n1.", "a"), ("a\n\n##", "a"), ("a\n-", "a"), ("a\n--", "a"), ("a\n=", "a"),
        ("a !", "a"), ("a $", "a"), ("a\n\n| *", "a"), ("```\na\n``", "```\na\n```"), ("- a\n- **", "- a\n- "),
        ("a <", "a"), ("a <su", "a"), ("a <sub>", "a"), ("a <br", "a"), ("a <br /", "a"), ("a<br>", "a"), ("<kbd>", ""),
        ("a **<u>", "a"), ("a <b><i>", "a"), ("<u>a</", "<u>a</u>"),
    ])
    func hidesDelimitersWithoutContent(source: String, visible: String) {
        #expect(provisionalDocument(source).hasSameContent(as: MarkdownDocument(parsing: visible)))
    }

    @Test("Shows incomplete links as text and hides incomplete images", arguments: [
        ("a [li", "a li"), ("a [link]", "a link"), ("a [link](", "a link"), ("a [link](http://b.c", "a link"), (
            "a [link](b \"ti",
            "a link",
        ),
        ("a [**li", "a **li**"), ("**a [link](b", "**a link**"), ("a ![", "a"), ("a ![im", "a"), ("a ![im](b", "a"),
        ("- [", "- "),
        (
            "- [x",
            "- ",
        ),
    ])
    func showsIncompleteLinksAsTextAndHidesIncompleteImages(source: String, visible: String) {
        #expect(provisionalDocument(source).hasSameContent(as: MarkdownDocument(parsing: visible)))
    }

    @Test("Shows a table as soon as its header arrives", arguments: [
        "| a", "| a | b", "| a | b |", "| a | b |\n", "| a | b |\n|", "| a | b |\n|:", "| a | b |\n| :--", "| a | b |\n|---|--",
        "a | b\n-|",
        "a | b\n--|--",
        "> | a | b |\n> |-", "- | a | b", "| a | b |\n|---|---|\n| **c",
    ])
    func showsATableAsSoonAsItsHeaderArrives(source: String) {
        let document = provisionalDocument(source)
        #expect(document.segments.count == 1)
        guard case .table = document.segments.first?.content else {
            Issue.record("Expected a table, but got \(document.blocks)")
            return
        }
        #expect(!document.text.contains { "|-*".contains($0) })
    }

    @Test("Leaves complete text alone", arguments: [
        "2 * 3 * 4", "snake_case", "a **b** c", "`a` b", "[a](b) c", "a [b] c", "$5 and $6", "The price is $5",
        "The $PATH variable",
        "Hello!", "a | b", "a ~ b", "f(x) = [1, 2]; a", "a ![b](c) d", "[^1]", "a - b",
        "```\n**a", "    **a", "**a\n\nb", "| a |\n|---|\n| b |", "---", "a\n\n", "<x>a", "a <b and c", "a < b", "a <b> </b> c",
        "5 * ",
        "1. a",
    ])
    func leavesCompleteTextAlone(source: String) {
        #expect(provisionalDocument(source).hasSameContent(as: MarkdownDocument(parsing: source)))
    }

    @Test("Never shows Markdown syntax while a message is streamed")
    func neverShowsMarkdownSyntaxWhileAMessageIsStreamed() {
        let source = """
        The **bold *idea*** is `simple`,<br>H<sub>2</sub>O and <kbd>Cmd</kbd> <u>**are**</u> [well known](https://example.com/a_b "Title") ~~never~~ ![Image](a.png).

        - First **item** with $x_1 + \\frac{1}{2}$
        - *Second*

        | **Name** | `Value` |
        |:---------|--------:|
        | *One*    | [1](b)  |

        $$
        \\sum_{i=1}^n i
        $$
        """
        var parser = MarkdownIncrementalParser()
        for character in source {
            parser.append(String(character))
            let text = parser.provisionalDocument.text
            #expect(
                !text.contains { "*`[]()|~$_\\!<>".contains($0) },
                "\(text.debugDescription) after \(parser.source.debugDescription)",
            )
        }
    }

    @Test("Never shows a list item as a heading that vanishes again", arguments: [
        "- one\n- two\n- three", "- one\n  - nested\n  - more\n- two", "1. one\n   - nested\n2. two", "Text\n- one\n- two",
        "> - one\n> - two", "- [ ] one\n- [x] two", "- a\n    - b\n        - c\n        - d\n    - e", "a = b\n= c",
        "Text\n---- a",
    ])
    func neverShowsAListItemAsAHeading(source: String) {
        var parser = MarkdownIncrementalParser()
        for character in source {
            parser.append(String(character))
            let hasHeading = parser.provisionalDocument.segments
                .contains { if case .heading = $0.content { true } else { false } }
            // The line below a paragraph makes it a heading according to the specification.
            #expect(!hasHeading, "after \(parser.source.debugDescription)")
        }
    }

    @Test("Source ranges stay within the source")
    func sourceRangesStayWithinTheSource() {
        for source in TestDocuments.mixed + TestDocuments.short {
            var parser = MarkdownIncrementalParser()
            for scalar in source.unicodeScalars {
                parser.append(String(scalar))
                let length = parser.source.utf8.count
                #expect(parser.provisionalDocument.blocks.allSatisfy { $0.sourceRange.upperBound <= length })
            }
        }
    }

    @Test("Nothing is closed after the end")
    func nothingIsClosedAfterTheEnd() {
        var parser = MarkdownIncrementalParser()
        parser.append("a **b")
        #expect(parser.document.text == "a **b")
        #expect(parser.provisionalDocument.text == "a b")
        parser.finish()
        #expect(parser.provisionalDocument.text == "a **b")
        #expect(parser.isFinished)
    }

    private func provisionalDocument(_ source: String) -> MarkdownDocument {
        var parser = MarkdownIncrementalParser()
        parser.append(source)
        return parser.provisionalDocument
    }
}

extension MarkdownDocument {
    /// Compares everything apart from the source and the positions in it.
    fileprivate func hasSameContent(as other: MarkdownDocument) -> Bool {
        segments == other.segments
    }
}
