#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitAccessibilityTests {
    /// The elements in the order in which VoiceOver visits them.
    private func elements(_ view: MarkdownTextView) -> [UIKitTextElement] {
        (0 ..< view.accessibilityElementCount())
            .compactMap { view.accessibilityElement(at: $0) as? UIKitUnitElement }
            .flatMap { $0.accessibilityElements ?? [] }
            .compactMap { $0 as? UIKitTextElement }
    }

    @Test("Headings, lists, tasks, code and quotes say what they are")
    func blocksSayWhatTheyAre() throws {
        let host =
            HostedTextView(
                "# Title\n\n- Item\n\n2. Two\n\n- [x] Done\n- [ ] Open\n\n```swift\nlet a = 1\n```\n\n---\n\n> One\n>\n> Two",
            )
        let elements = elements(host.textView)
        #expect(elements.map(\.accessibilityLabel) == [
            "Title", "• Item", "2. Two", "Done", "Open", "Swift Code\nlet a = 1", "Quote, One", "Two",
        ])
        #expect(elements.map(\.accessibilityValue) == [nil, nil, nil, "Checked", "Not checked", nil, nil, nil])
        #expect(elements.map { $0.accessibilityTraits.contains(.header) } == [true] + Array(repeating: false, count: 7))
        #expect(elements.allSatisfy { $0.accessibilityTraits.contains(.staticText) })
        let heading = try #require(elements[0].accessibilityAttributedLabel)
        #expect(heading.attribute(.accessibilityTextHeadingLevel, at: 0, effectiveRange: nil) as? Int == 1)
    }

    @Test("Links are elements between the text around them, and can be activated")
    func linksAreElements() {
        let host =
            HostedTextView("Go to **[this page](https://example.com/1)** or ![a cat](cat.png), [that](https://example.com/2)")
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        let elements = elements(host.textView)
        #expect(elements.map(\.accessibilityLabel) == ["Go to ", "this page", " or a cat, ", "that"])
        #expect(elements.map { $0.accessibilityTraits.contains(.link) } == [false, true, false, true])
        #expect(elements.map { $0.accessibilityActivate() } == [false, true, false, true])
        #expect(delegate.urls.map(\.absoluteString) == ["https://example.com/1", "https://example.com/2"])
        #expect(elements
            .allSatisfy { $0.accessibilityFrame.width > 0 && $0.accessibilityFrame.contains($0.accessibilityActivationPoint) })
    }

    @Test("An image on its own is an image, in a link also a link, and decoration is skipped")
    func imagesSayWhatTheyAre() {
        let host = HostedTextView("""
        ![A cat](a.png)

        ![](b.png)

        ![One](c.png) ![](d.png "Two")

        [![A dog](e.png)](https://example.com/1)

        [![](f.png)](https://example.com/2)
        """)
        host.textView.imageLoader = nil
        host.textView.layoutIfNeeded()
        let elements = elements(host.textView)
        #expect(elements.map(\.accessibilityLabel) == ["A cat", "One", "Two", "A dog", "example.com"])
        #expect(elements.allSatisfy { $0.accessibilityTraits.contains(.image) && !$0.accessibilityTraits.contains(.staticText) })
        #expect(elements.map { $0.accessibilityTraits.contains(.link) } == [false, false, false, true, true])
        // The frame is the one of the image and not as wide as the text.
        #expect(elements.allSatisfy { $0.accessibilityFrame.width > 0 && $0.accessibilityFrame.width < 200 })
    }

    @Test("Elements stay the same while text arrives")
    func elementsStayTheSame() throws {
        let host = HostedTextView("One\n\nTwo")
        let first = try #require(host.textView.accessibilityElement(at: 0) as? UIKitUnitElement)
        let last = try #require(host.textView.accessibilityElement(at: 1) as? UIKitUnitElement)
        host.textView.document = MarkdownDocument(parsing: "One\n\nTwo and more\n\nThree")
        #expect(host.textView.accessibilityElementCount() == 3)
        #expect(host.textView.accessibilityElement(at: 0) as? UIKitUnitElement === first)
        #expect(host.textView.accessibilityElement(at: 1) as? UIKitUnitElement === last)
        #expect((last.accessibilityElements?.first as? UIKitTextElement)?.accessibilityLabel == "Two and more")
        #expect(host.textView.index(ofAccessibilityElement: last) == 1)
    }

    @Test("Parts that are not laid out yet have elements as well")
    func partsWithoutALayoutHaveElements() throws {
        let host = HostedTextView(TestDocuments.long(paragraphs: 3000))
        #expect(!host.textView.controller.layout.isComplete)
        let count = host.textView.accessibilityElementCount()
        #expect(count == host.textView.document.segments.count)
        let element = try #require(host.textView.accessibilityElement(at: count - 1) as? UIKitUnitElement)
        #expect(element.accessibilityFrame.minY > 10000)
        #expect(host.textView.index(ofAccessibilityElement: element) == count - 1)
    }
}
#endif
