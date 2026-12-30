#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitWideContentTests {
    // MARK: - Private Properties
    private static let source = "Text\n\n```\n\(WideContentTests.wideLine)\nshort\n```\n\nEnd"

    private let host = HostedTextView(source)
    private var view: MarkdownTextView { host.textView }

    // MARK: - Methods
    private func content() throws -> WideContent {
        try #require(view.controller.layout.wideContent(ofUnitAt: 1))
    }

    private func range(of text: String) -> NSRange {
        (view.document.text as NSString).range(of: text)
    }

    /// Creates the scroll view like the first touch does.
    private func scrollView() throws -> UIKitWideContentScrollView {
        let content = try content()
        view.prepareForScrolling(at: CGPoint(x: content.frame.midX, y: content.frame.midY))
        return try #require(view.wideContentScrollViews[content.id])
    }

    @Test("Only a touch on wide code creates a scroll view, which covers the code and receives no touches")
    func aTouchCreatesTheScrollView() throws {
        view.prepareForScrolling(at: CGPoint(x: 10, y: 5))
        #expect(view.wideContentScrollViews.isEmpty)
        let scrollView = try scrollView()
        #expect(try scrollView === self.scrollView() && view.wideContentScrollViews.count == 1)
        let content = try content()
        #expect(scrollView.frame == content.frame)
        #expect(scrollView.contentSize.width == content.frame.width + content.maximumOffset)
        #expect(scrollView.panGestureRecognizer.view === view)
        let hit = view.hitTest(CGPoint(x: content.frame.midX, y: content.frame.midY), with: nil)
        #expect(hit === view.selectionView)
    }

    @Test("Moving the scroll view moves the code, also beyond its edges, and draws nothing that was visible before")
    func theScrollViewMovesTheCode() throws {
        let scrollView = try scrollView()
        for layer in view.renderer.visibleLayers { layer.displayIfNeeded() }
        let count = view.renderer.drawCount
        for offset in stride(from: 0, through: 60, by: 5) {
            scrollView.contentOffset.x = CGFloat(offset)
            for layer in view.renderer.visibleLayers { layer.displayIfNeeded() }
        }
        #expect(try content().offset == 60)
        // The next part of the line is prepared as soon as the code moves.
        #expect(view.renderer.drawCount - count <= 1)
        scrollView.contentOffset.x = -30
        #expect(try content().offset == -30)
    }

    @Test("The scroll view follows when the code is scrolled by something else, and goes away with the code")
    func theScrollViewFollows() throws {
        let scrollView = try scrollView()
        try view.controller.scroll(content().id, to: 100)
        #expect(scrollView.contentOffset.x == 100)
        view.document = MarkdownDocument(parsing: Self.source.replacing("short", with: WideContentTests.wideLine + " and more"))
        host.window.layoutIfNeeded()
        let content = try content()
        #expect(content.offset == 100 && scrollView.contentOffset.x == 100)
        #expect(scrollView.contentSize.width == content.frame.width + content.maximumOffset)
        view.document = MarkdownDocument(parsing: "Something else")
        host.window.layoutIfNeeded()
        #expect(view.wideContentScrollViews.isEmpty && scrollView.superview == nil)
        #expect(view.gestureRecognizers?.contains(scrollView.panGestureRecognizer) == false)
    }

    @Test("At an edge, a movement beyond it is left to the views around the text")
    func movementsBeyondTheEdge() throws {
        let scrollView = try scrollView()
        let point = CGPoint(x: 100, y: 10)
        #expect(!scrollView.canScroll(from: point, translation: CGPoint(x: 10, y: 0)))
        #expect(scrollView.canScroll(from: point, translation: CGPoint(x: -10, y: 0)))
        try view.controller.scroll(content().id, to: 50)
        #expect(scrollView.canScroll(from: CGPoint(x: 150, y: 10), translation: CGPoint(x: 10, y: 0)))
        try view.controller.scroll(content().id, to: content().maximumOffset)
        let end = CGPoint(x: scrollView.bounds.midX, y: 10)
        #expect(!scrollView.canScroll(from: end, translation: CGPoint(x: -10, y: 0)))
        #expect(scrollView.canScroll(from: end, translation: CGPoint(x: 10, y: 0)))
        // Another block has its own gesture.
        #expect(!scrollView.canScroll(from: CGPoint(x: end.x, y: 500), translation: CGPoint(x: 10, y: 0)))
    }

    // MARK: Selection
    @Test("Selecting text that is cut off scrolls to it, but selecting the same text again does not")
    func selectingScrollsToTheText() throws {
        let end = NSRange(location: range(of: "\"\nshort").location - 4, length: 4)
        view.selectedRange = end
        let content = try content()
        let rect = try #require(view.controller.layout.textRects(for: end).first)
        #expect(content.offset > 0 && content.frame.contains(rect) && rect.width > 20)
        view.controller.scroll(content.id, to: 0)
        view.selectedRange = end
        #expect(try self.content().offset == 0)
    }

    @Test("Text that is selected together with a new document becomes visible as well")
    func selectingInANewDocument() throws {
        view.document = MarkdownDocument(parsing: "New\n\n```\n\(WideContentTests.wideLine)!\n```")
        view.selectedRange = range(of: "\"!")
        host.window.layoutIfNeeded()
        #expect(try content().offset > 0)
    }

    @Test("There are only handles for the ends that are visible")
    func handlesOfVisibleEnds() throws {
        view.prepareForTouches()
        let selection = try #require(view.selectionView)
        let selected = UIKitTextRange(range(of: "text = \"wide"))
        func handles() -> [Bool] {
            let rects = selection.selectionRects(for: selected)
            return [rects.first { $0.containsStart }, rects.first { $0.containsEnd }].map { ($0?.rect.minX ?? -1) >= 0 }
        }
        #expect(handles() == [true, true])
        let start = view.controller.layout.caretRect(at: selected.range.location).minX
        try view.controller.scroll(content().id, to: start + 20)
        #expect(handles() == [false, true])
    }

    @Test("Extending the selection with the keyboard keeps the moving end visible")
    func extendingWithTheKeyboard() throws {
        view.prepareForTouches()
        let selection = try #require(view.selectionView)
        let line = range(of: WideContentTests.wideLine)
        selection.selectedTextRange = UIKitTextRange(NSRange(location: line.location, length: 4))
        #expect(try content().offset == 0)
        selection.selectedTextRange = UIKitTextRange(line)
        #expect(try content().offset == content().maximumOffset)
        selection.selectedTextRange = UIKitTextRange(NSRange(location: line.location, length: 4))
        #expect(try content().offset < 60)
    }

    // MARK: VoiceOver
    @Test("Swiping with three fingers scrolls code by a page until its edge is reached")
    func scrollingWithVoiceOver() throws {
        let unit = try #require(view.accessibilityElement(at: 1) as? UIKitUnitElement)
        let element = try #require(unit.accessibilityElements?.last as? UIKitTextElement)
        #expect(!element.accessibilityScroll(.right))
        var pages = 0
        while element.accessibilityScroll(.left) { pages += 1 }
        #expect(try pages > 1 && content().offset == content().maximumOffset)
        #expect(element.accessibilityScroll(.right))
        let text = try #require((view.accessibilityElement(at: 0) as? UIKitUnitElement)?.accessibilityElements?.first)
        #expect((text as? UIKitTextElement)?.accessibilityScroll(.left) == false)
    }
}
#endif
