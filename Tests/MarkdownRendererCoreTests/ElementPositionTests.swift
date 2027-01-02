import Foundation
import Testing
@testable import MarkdownRendererCore

/// Finding links and images by their position in the text.
struct ElementPositionTests {
    private func link(at text: String, in document: MarkdownDocument) -> (destination: String, text: String)? {
        let content = document.text as NSString
        return document.link(at: content.range(of: text).location)
            .flatMap { element in element.link.map { ($0.destination, content.substring(with: element.range)) } }
    }

    private func source(of element: MarkdownElement?) -> String? {
        if case let .image(image) = element?.content { image.source } else { nil }
    }

    @Test("Finds the link around a word, wherever it is", arguments: [
        "Some text with [a **nested** link](https://example.com) 👩‍👩‍👧",
        "# 👩‍👩‍👧 [a **nested** link](https://example.com)",
        "- one\n- two\n\n  > [a **nested** link](https://example.com)",
        "***\n\n**_[a **nested** link](https://example.com)_**",
        "Text[^1]\n\n[^1]: [a **nested** link](https://example.com)",
    ])
    func findsLink(source: String) throws {
        let document = MarkdownDocument(parsing: source)
        for word in ["a nested", "nested", "link"] {
            let link = try #require(link(at: word, in: document))
            #expect(link.destination == "https://example.com")
            #expect(link.text == "a nested link")
        }
    }

    @Test("Finds links and images in the cells of a table")
    func findsElementsInTable() throws {
        let document = MarkdownDocument(parsing: """
        | a | [b](https://b.com) |
        |---|---|
        | 😀 | ![c](c.png) |
        | [d](https://d.com) | e |
        """)
        #expect(link(at: "b", in: document)?.destination == "https://b.com")
        #expect(link(at: "d", in: document)?.destination == "https://d.com")
        #expect(link(at: "a", in: document) == nil)
        #expect(link(at: "e", in: document) == nil)
        let offset = (document.text as NSString).range(of: "\u{FFFC}").location
        let image = try #require(document.image(at: offset))
        #expect(source(of: image) == "c.png")
        #expect(image.range == NSRange(location: offset, length: 1))
    }

    @Test("An image in a link is both, and the image next to it is not confused with it")
    func findsLinkedImage() {
        let document = MarkdownDocument(parsing: "![a](a.png) [![b](b.png) text](https://example.com)")
        #expect(source(of: document.image(at: 0)) == "a.png")
        #expect(document.image(at: 0)?.link == nil)
        #expect(document.link(at: 0) == nil)
        #expect(source(of: document.image(at: 2)) == "b.png")
        #expect(document.image(at: 2)?.link?.destination == "https://example.com")
        #expect(document.link(at: 2)?.range == NSRange(location: 2, length: 6))
        #expect(document.image(at: 4) == nil)
        #expect(document.link(at: 4)?.link?.destination == "https://example.com")
    }

    @Test("Finds the only image in a text, but not one of several and none in a link", arguments: [
        ("one ![a](a.png) image", 4), ("![a](a.png) image", 0), ("![a](a.png) and ![b](b.png)", nil),
        ("**![a](a.png)** and [![b](b.png)](https://b.com)", 0), ("[![b](b.png)](https://b.com)", nil), ("no image", nil),
    ])
    func findsOnlyImage(source: String, offset: Int?) throws {
        let document = MarkdownDocument(parsing: source)
        #expect(try document.onlyImage(in: #require(document.segments.first).textRange)?.range.location == offset)
    }

    @Test("Images in other cells of a table do not count")
    func findsOnlyImageInCell() {
        let document = MarkdownDocument(parsing: "| ![a](a.png) | ![b](b.png) b |\n|---|---|")
        #expect(document.onlyImage(in: NSRange(location: 0, length: 1))?.range.location == 0)
        #expect(document.onlyImage(in: NSRange(location: 2, length: 3))?.range.location == 2)
        #expect(document.onlyImage(in: NSRange(location: 0, length: 5)) == nil)
    }

    @Test("All links and images come in reading order, and a link comes before the image in it")
    func findsAllElements() {
        let document = MarkdownDocument(parsing: """
        # [one](1)

        > *[two](2) ![three](3)*

        | [four](4) |
        |---|
        | [![six](6)](5) |

        `[no](no)` [](empty)
        """)
        let destinations = document.elements.map { element in
            switch element.content {
            case let .link(link): link.destination
            case let .image(image): image.source
            }
        }
        #expect(destinations == ["1", "2", "3", "4", "5", "6"])
        #expect(document.elements.map(\.range).allSatisfy { $0.length > 0 })
    }

    @Test("A link has a URL if its address is valid")
    func urlsOfLinks() {
        func url(_ destination: String) -> String? {
            MarkdownLink(destination: destination, title: nil, content: []).url?.absoluteString
        }
        #expect(url("https://example.com/ä?b=1") == "https://example.com/%C3%A4?b=1")
        #expect(url("page.html") == "page.html")
        #expect(url("") == nil)
        #expect(url("https://[") == nil)
    }

    @Test("Finds nothing between blocks, in code and outside of the text", arguments: [-1, 0, 4, 5, 9, 10, 1000, .max])
    func findsNothingElsewhere(offset: Int) {
        let document = MarkdownDocument(parsing: "text\n\n```\n[a](b)\n```\n\n***")
        #expect(document.link(at: offset) == nil)
        #expect(document.image(at: offset) == nil)
        #expect(MarkdownDocument(parsing: "").link(at: offset) == nil)
    }

    @Test("Finding the last of many links in a paragraph takes no longer than reading the text", .timeLimit(.minutes(1)))
    func isLinear() {
        let document = MarkdownDocument(parsing: String(repeating: "[a](b) *c* ", count: 20000) + "[end](https://example.com)")
        let duration = ContinuousClock().measure {
            let length = (document.text as NSString).length
            #expect(document.link(at: length - 1)?.link?.destination == "https://example.com")
            #expect(document.onlyImage(in: NSRange(location: 0, length: length)) == nil)
            #expect(document.elements.count == 20001)
        }
        #expect(duration < .seconds(2))
    }
}
