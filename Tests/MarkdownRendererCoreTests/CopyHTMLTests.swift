import Foundation
import Testing
@testable import MarkdownRendererCore

struct CopyHTMLTests {
    // MARK: - Private Properties
    private static let encoding = "<meta charset=\"utf-8\">"

    // MARK: - Methods
    private func html(_ source: String, _ part: String? = nil) throws -> String {
        let document = MarkdownDocument(parsing: source)
        let text = document.text as NSString
        let range = part.map { text.range(of: $0) } ?? NSRange(location: 0, length: text.length)
        try #require(range.location != NSNotFound)
        let html = document.copyHTML(in: range)
        try #require(html.hasPrefix(Self.encoding))
        return String(html.dropFirst(Self.encoding.count))
    }

    @Test("Keeps the structure of a document", arguments: [
        (
            "# Title\n\nSome **bold *text***\\\nand `a < b`",
            "<h1>Title</h1><p>Some <strong>bold <em>text</em></strong><br>and "
                + "<code>a &lt; b</code></p>",
        ),
        ("- a\n- b\n  1. c\n  2. d\n- e", "<ul><li>a</li><li>b<ol><li>c</li><li>d</li></ol></li><li>e</li></ul>"),
        ("3. a\n\n   b\n4. c", "<ol start=\"3\"><li><p>a</p><p>b</p></li><li><p>c</p></li></ol>"),
        ("- a\n\n1. b", "<ul><li>a</li></ul><ol><li>b</li></ol>"),
        ("- [x] a\n- [ ] b", "<ul><li>☑ a</li><li>☐ b</li></ul>"),
        ("> a\n>\n> - b\n\nc", "<blockquote><p>a</p><ul><li>b</li></ul></blockquote><p>c</p>"),
        ("```swift\na\n\n  b\n```\n\n---\n\nc", "<pre><code>a\n\n  b</code></pre><hr><p>c</p>"),
        (
            "| a | b |\n|---|--:|\n| **c** | |",
            "<table><tr><th>a</th><th style=\"text-align: right\">b</th></tr>"
                + "<tr><td><strong>c</strong></td><td style=\"text-align: right\"></td></tr></table>",
        ),
        ("a[^1]\n\n[^1]: b", "<p>a<sup>1</sup></p><div><sup>1</sup> <p>b</p></div>"),
        ("$x<y$ and\n\n$$\nz\n$$", "<p>$x&lt;y$ and</p><p>$$z$$</p>"),
    ])
    func keepsTheStructureOfADocument(source: String, expected: String) throws {
        #expect(try html(source) == expected)
    }

    @Test("Long code blocks stay in one piece")
    func longCodeBlocksStayInOnePiece() throws {
        let code = (0 ..< 200).map { "line \($0)" }.joined(separator: "\n")
        #expect(try html("```\n\(code)\n```\n\n```\nb\n```") == "<pre><code>\(code)</code></pre><pre><code>b</code></pre>")
    }

    @Test("Long tables stay in one piece")
    func longTablesStayInOnePiece() throws {
        let lines = (0 ..< 100).map { "| a\($0) | b\($0) |" }.joined(separator: "\n")
        let table = "| a | b |\n|---|---|\n\(lines)"
        let rows = (0 ..< 100).map { "<tr><td>a\($0)</td><td>b\($0)</td></tr>" }
        #expect(try html(table) == "<table><tr><th>a</th><th>b</th></tr>\(rows.joined())</table>")

        // The first chunk ends with row 28.
        let list = "- " + table.replacing("\n", with: "\n  ")
        let end = "<tr><td></td><td>b28</td></tr>"
        #expect(try html(list, "b28\na29") == "<table>\(end)<tr><td>a29</td><td></td></tr></table>")
        #expect(try html(list, "b28\na29\tb29\na30") == "<table>\(end)\(rows[29])<tr><td>a30</td><td></td></tr></table>")
        #expect(try html(list, "a29") == "a29")
    }

    @Test("Only contains the selected part", arguments: [
        ("# A title", "title", "title"),
        ("- one **two three**\n- four", "two", "<strong>two</strong>"),
        ("- one **two three**\n- four", "three\nfo", "<ul><li><strong>three</strong></li><li>fo</li></ul>"),
        ("1. a\n\n   b\n2. c", "b\nc", "<ol><li><p>b</p></li><li><p>c</p></li></ol>"),
        ("| a | b |\n|---|---|\n| cd | e |", "d", "d"),
        ("| a | b |\n|---|---|\n| cd | e |", "b\nc", "<table><tr><th></th><th>b</th></tr><tr><td>c</td><td></td></tr></table>"),
        ("H<sub>2</sub>O <u>*is*</u> <kbd>Cmd</kbd>", "2O is Cm", "<sub>2</sub>O <u><em>is</em></u> <kbd>Cm</kbd>"),
        ("| a |\n|---|\n| b<br>c<sup>d</sup> |", "b\u{2028}cd", "b<br>c<sup>d</sup>"),
        ("a [link](https://b.c) d", "in", "<a href=\"https://b.c\">in</a>"),
        ("👍🏽 é", "é", "é"),
    ])
    func onlyContainsTheSelectedPart(source: String, part: String, expected: String) throws {
        #expect(try html(source, part) == expected)
    }

    @Test("Contains nothing that another app would run or load", arguments: [
        ("[a](javascript:alert(1))", "<p>a</p>"), ("[a](file:///etc/passwd)", "<p>a</p>"), ("[a](page.html)", "<p>a</p>"),
        ("![cat](https://a.b/c.png)", "<p>cat</p>"), ("<script>x</script>", "<pre>&lt;script&gt;x&lt;/script&gt;</pre>"),
        ("a <img src=x onerror=y>", "<p>a &lt;img src=x onerror=y&gt;</p>"),
        ("a <b onclick=x>b</b>", "<p>a <strong>b</strong></p>"),
        ("[a](https://b.c/\"onclick=\"x)", "<p><a href=\"https://b.c/&quot;onclick=&quot;x\">a</a></p>"),
        ("[a](HTTPS://b.c?d&e)", "<p><a href=\"HTTPS://b.c?d&amp;e\">a</a></p>"),
    ])
    func containsNothingThatAnotherAppWouldRunOrLoad(source: String, expected: String) throws {
        #expect(try html(source) == expected)
    }

    @Test("Handles every range of every document", arguments: TestDocuments.mixed)
    func handlesEveryRangeOfEveryDocument(source: String) {
        let document = MarkdownDocument(parsing: source)
        let length = document.text.utf16.count
        for location in stride(from: -1, through: length + 1, by: 3) {
            for end in stride(from: location, through: length + 1, by: 7) {
                let html = document.copyHTML(in: NSRange(location: location, length: end - location))
                let opening = html.matches(of: /<(?!meta|br|hr)[a-z]/).count
                #expect(opening == html.matches(of: /<\//).count, "\(html)")
            }
        }
        #expect(document.copyHTML(in: NSRange(location: NSNotFound, length: 1)).isEmpty)
    }
}
