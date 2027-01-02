import CoreGraphics
import Foundation
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// The parts of a text that an app can add a menu or an action to.
struct TextItemTests {
    /// Stands for a menu or an action.
    private final class Handler {}

    private let document = MarkdownDocument(parsing: "[a](HTTPS://example.com) ![b](b.png) [![c](c.png)](mailto:c@c.com)")

    private func link(_ destination: String) -> MarkdownLink {
        MarkdownLink(destination: destination, title: nil, content: [.text("a")])
    }

    private func loadedImage() throws -> MarkdownLoadedImage {
        let context = try #require(CGContext(
            data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
        ))
        return try MarkdownLoadedImage(cgImage: #require(context.makeImage()))
    }

    // MARK: Types
    @Test("The scheme of a link comes before all links, whatever its case, and everything else last")
    func prefersScheme() {
        #expect(link("HTTPS://example.com").itemKinds == [.link(scheme: "https"), .link(scheme: nil), .any])
        #expect(link("page.html").itemKinds == [.link(scheme: nil), .any])
        #expect(MarkdownItemType.link(scheme: "MailTo").kinds == [.link(scheme: "mailto")])
    }

    @Test("An item only becomes one of a type that fits")
    func convertsToMatchingType() throws {
        let items = document.items(of: .any)
        let (link, image, linkedImage) = try (#require(items.first), items[1], #require(items.last))
        #expect(link.converted(to: .link)?.content.destination == "HTTPS://example.com")
        #expect(link.converted(to: .link)?.range == NSRange(location: 0, length: 1))
        #expect(link.converted(to: .link(schemes: ["http", "https"])) != nil)
        #expect(link.converted(to: .link(scheme: "mailto")) == nil)
        #expect(link.converted(to: .image) == nil)
        #expect(image.converted(to: .image)?.content.source == "b.png")
        #expect(image.converted(to: .link) == nil)
        #expect(linkedImage.converted(to: .any) == linkedImage)
    }

    @Test("A document returns all items of a type, and an image knows the link around it")
    func itemsOfDocument() {
        #expect(document.items(of: .link).map(\.content.destination) == ["HTTPS://example.com", "mailto:c@c.com"])
        #expect(document.items(of: .link(scheme: "mailto")).count == 1)
        #expect(document.items(of: .any).count == 4)
        let images = document.items(of: .image)
        #expect(images.map(\.link?.destination) == [nil, "mailto:c@c.com"])
        #expect(images.map(\.plainText) == ["b", "c"])
        #expect(images.allSatisfy { $0.frame == nil && $0.loadedImage == nil })
        #expect(document.items(of: .link).allSatisfy { $0.link == $0.content })
    }

    @Test("An image is inline if it has text next to it, just like the layout sees it")
    func inlineImages() {
        let document = MarkdownDocument(parsing: """
        ![alone](1) [![linked](2)](x)
        **![next line](3)**

        Text ![in a sentence](4)

        # ![in a heading](5)

        | ![in a cell](6) | Text ![next to text](7) |
        |---|---|
        """)
        #expect(document.items(of: .image(type: .standalone)).map(\.content.source) == ["1", "2", "3", "6"])
        #expect(document.items(of: .image(type: .inline)).map(\.content.source) == ["4", "5", "7"])
        #expect(document.items(of: .image).count == 7)
    }

    #if os(macOS)
    @Test("A scheme that no link can have stops a debug build", arguments: ["https:", "my_app", "", "1a"])
    func invalidSchemes(scheme: String) async {
        await #expect(processExitsWith: .failure) { [scheme] in
            _ = MarkdownItemType.link(scheme: scheme)
        }
    }
    #endif

    // MARK: Identity
    @Test("An item keeps its identity when its image has been loaded or it has moved, but is not equal anymore")
    func identity() throws {
        let item = try #require(document.items(of: .image).first)
        var (loaded, moved) = (item, item)
        loaded.loadedImage = try loadedImage()
        moved.frame = CGRect(x: 0, y: 0, width: 10, height: 10)
        for other in [loaded, moved] {
            #expect(other.id == item.id)
            #expect(other != item)
            #expect(other == other)
        }
        #expect(loaded.loadedImage?.isAnimated == false)
        let sameText = MarkdownDocument(parsing: document.source + " more").items(of: .image)[0]
        #expect(sameText.id != item.id)
    }

    // MARK: Handlers
    @Test("The most specific handler wins, and turning off one type leaves the others alone")
    func handlers() {
        var handlers = ItemHandlers<Handler>()
        let (any, link, mail) = (Handler(), Handler(), Handler())
        #expect(handlers.isEmpty)
        handlers.set(any, for: .any)
        handlers.set(link, for: .link(scheme: nil))
        handlers.set(mail, for: .link(scheme: "mailto"))
        let image: [ItemKind] = [.image(type: .inline), .image(type: nil), .any]
        #expect(handlers.handler(for: self.link("mailto:a").itemKinds) === mail)
        #expect(handlers.handler(for: self.link("https:a").itemKinds) === link)
        #expect(handlers.handler(for: image) === any)

        handlers.set(nil, for: .link(scheme: "https"))
        #expect(handlers.handler(for: self.link("https:a").itemKinds) == nil)
        #expect(handlers.handler(for: self.link("http:a").itemKinds) === link)
        handlers.set(nil, for: .link(scheme: nil))
        #expect(handlers.handler(for: self.link("mailto:a").itemKinds) == nil)
        #expect(handlers.handler(for: image) === any)
        handlers.set(mail, for: .link(scheme: "mailto"))
        #expect(handlers.handler(for: self.link("mailto:a").itemKinds) === mail)
        handlers.set(nil, for: .image(type: .inline))
        #expect(handlers.handler(for: image) == nil)
        #expect(handlers.handler(for: [.image(type: .standalone), .image(type: nil), .any]) === any)
        handlers.set(nil, for: .any)
        #expect(handlers.isEmpty)
        #expect(handlers.handler(for: image) == nil)
    }
}
