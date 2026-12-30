#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitScrollingTests {
    @Test("The text on screen stays in place when the heights above it become known")
    func theTextOnScreenStaysInPlace() async throws {
        let source = TestDocuments.long(paragraphs: 3000)
        let stage = TestStage(source, size: CGSize(width: 320, height: 300), font: .systemFont(ofSize: 13.2))
        stage.scroll(to: (stage.view.frame.height * 0.7).rounded())
        stage.settle()
        #expect(!stage.view.controller.layout.isComplete)
        func topUnit() throws -> (id: MarkdownSegment.ID, distance: CGFloat) {
            let position = stage.scrollView.contentView.bounds.minY
            let layout = stage.view.controller.layout
            let unit = try layout.units[#require(layout.unitIndex(closestTo: position))]
            return (unit.id, unit.frame.minY - position)
        }
        let height = stage.view.frame.height
        let before = try topUnit()
        try await stage.settleCompletely()
        let after = try topUnit()
        #expect(stage.view.frame.height != height)
        #expect(after.id == before.id && abs(after.distance - before.distance) < 1)
        #expect(stage.view.layers.units.keys.contains { $0.unit == after.id })
    }

    @Test("Text that becomes visible is laid out at once, also after a jump")
    func visibleTextIsNeverEstimated() {
        let source = TestDocuments.long(paragraphs: 4000)
        let stage = TestStage(source, size: CGSize(width: 320, height: 300), font: .systemFont(ofSize: 13.3))
        for fraction in [0.2, 0.9, 0.5] {
            stage.scroll(to: (stage.view.frame.height * fraction).rounded())
            let layout = stage.view.controller.layout
            let visible = layout.units[layout.unitIndices(in: stage.view.shownArea)]
            #expect(!visible.isEmpty && visible.allSatisfy { $0.content != nil })
            #expect(!layout.isComplete)
        }
    }

    @Test("The view follows a scroll view it is only a part of, and one it is moved to")
    func followsAnyScrollView() {
        let stage = TestStage("Hello", isScrolling: false)
        let view = MarkdownTextView(frame: CGRect(x: 0, y: 2000, width: 300, height: 5000))
        view.document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: 100))
        final class FlippedView: NSView {
            override var isFlipped: Bool { true }
        }
        func scrollView() -> NSScrollView {
            let scrollView = NSScrollView(frame: stage.view.frame)
            scrollView.documentView = FlippedView(frame: CGRect(x: 0, y: 0, width: 300, height: 9000))
            stage.window.contentView?.addSubview(scrollView)
            return scrollView
        }
        let (first, second) = (scrollView(), scrollView())
        first.documentView?.addSubview(view)
        stage.settle()
        #expect(view.layers.units.isEmpty)
        first.contentView.scroll(to: CGPoint(x: 0, y: 2500))
        #expect(!view.layers.units.isEmpty && view.shownArea.minY == 500)
        first.contentView.scroll(to: .zero)
        #expect(view.layers.units.isEmpty)
        second.documentView?.addSubview(view)
        view.needsLayout = true
        stage.settle()
        second.contentView.scroll(to: CGPoint(x: 0, y: 3000))
        #expect(!view.layers.units.isEmpty && view.shownArea.minY == 1000)
    }

    @Test("The view notices that a row of a table around it was moved")
    func noticesThatAnAncestorWasMoved() {
        let stage = TestStage("Hello", isScrolling: false)
        let scrollView = NSScrollView(frame: stage.view.frame)
        scrollView.documentView = NSView(frame: CGRect(x: 0, y: 0, width: 300, height: 9000))
        let row = NSView(frame: CGRect(x: 0, y: 0, width: 300, height: 5000))
        let view = MarkdownTextView(frame: row.bounds)
        view.document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: 100))
        row.addSubview(view)
        scrollView.documentView?.addSubview(row)
        stage.window.contentView?.addSubview(scrollView)
        stage.settle()
        let shown = view.shownArea
        // For example because the height of a row above it changed, while the scroll view stays where it is.
        row.frame.origin.y -= 1000
        stage.settle()
        #expect(abs(view.shownArea.minY - shown.minY) == 1000 && view.shownArea == view.visibleRect)
        let layout = view.controller.layout
        let visible = layout.units[layout.unitIndices(in: view.visibleRect)]
        #expect(visible.allSatisfy { unit in view.layers.units.keys.contains { $0.unit == unit.id } })
    }

    @Test("The view lays out ahead in the scrolling direction")
    func laysOutAhead() async throws {
        let stage = TestStage(TestDocuments.long(paragraphs: 300), size: CGSize(width: 320, height: 300))
        func shownArea() -> CGRect {
            stage.view.layers.units.values.map(\.layer.frame).reduce(.null) { $0.union($1) }
        }
        // How much is laid out in advance depends on the speed of the computer.
        try await stage.settleCompletely()
        stage.scroll(to: 1000)
        #expect(shownArea().maxY > 1600 && shownArea().minY > 700)
        stage.scroll(to: 990)
        #expect(shownArea().minY < 700)
    }

    // MARK: Size
    @Test("A table that measures without a width gets the height for the width that follows")
    func theHeightInATableIsRightAtOnce() {
        let scrollView = NSScrollView(frame: CGRect(x: 0, y: 0, width: 300, height: 300))
        let view = MarkdownTextView()
        scrollView.documentView = view
        view.document = MarkdownDocument(parsing: String(repeating: "Words that wrap. ", count: 17))
        let ideal = view.intrinsicContentSize.width
        #expect(ideal > 1000)
        // Without any width so far, the visible width is the best guess.
        #expect(view.intrinsicContentSize.height == view.sizeThatFits(CGSize(width: 300, height: 0)).height)

        view.frame.size = CGSize(width: 250, height: 100)
        let height = view.intrinsicContentSize.height
        #expect(height == view.sizeThatFits(CGSize(width: 250, height: 0)).height)
        // The table lets the row grow as wide as its content wants to be.
        view.frame.size = CGSize(width: ideal, height: 100)
        #expect(view.isWidthTemporary && view.intrinsicContentSize.height == height)

        // In a view that scrolls horizontally, the same width is final.
        scrollView.hasHorizontalScroller = true
        #expect(!view.isWidthTemporary && view.intrinsicContentSize.height < 30)
    }

    @Test("A view that really is wider than its scroll view shows its text")
    func aViewCanBeWiderThanItsScrollView() {
        let stage = TestStage("Hello", isScrolling: false)
        let scrollView = NSScrollView(frame: stage.view.frame)
        let view = MarkdownTextView(frame: CGRect(x: 0, y: 0, width: scrollView.frame.width + 600, height: 5000))
        view.document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: 60))
        scrollView.documentView = view
        stage.window.contentView?.addSubview(scrollView)
        stage.settle()
        let layout = view.controller.layout
        #expect(view.isWidthTemporary && layout.width == view.frame.width && !view.layers.units.isEmpty)
        #expect(layout.units[layout.unitIndices(in: view.shownArea)].allSatisfy { $0.content != nil })
    }

    @Test("The height follows from the width, and a short message is narrower")
    func theSizeFollowsFromTheWidth() {
        let view = MarkdownTextView()
        view.document = MarkdownDocument(parsing: "Short")
        let short = view.sizeThatFits(CGSize(width: 300, height: 0))
        #expect(short.width < 50 && short.height < 30 && view.intrinsicContentSize == short)
        view.document = MarkdownDocument(parsing: String(repeating: "Words that wrap. ", count: 20))
        let narrow = view.sizeThatFits(CGSize(width: 150, height: 0))
        let wide = view.sizeThatFits(CGSize(width: 300, height: 0))
        #expect(narrow.height > wide.height && wide.height > short.height && wide.width > 250)
    }

    @Test("A chat bubble fits its text, also while the text grows")
    func aChatBubbleFitsItsText() {
        let stage = TestStage("", isScrolling: false)
        let bubble = NSView()
        let view = MarkdownTextView()
        for view in [bubble, view] {
            view.translatesAutoresizingMaskIntoConstraints = false
        }
        stage.window.contentView?.addSubview(bubble)
        bubble.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: bubble.topAnchor, constant: 8),
            view.bottomAnchor.constraint(equalTo: bubble.bottomAnchor, constant: -8),
            view.leadingAnchor.constraint(equalTo: bubble.leadingAnchor, constant: 8),
            view.trailingAnchor.constraint(equalTo: bubble.trailingAnchor, constant: -8),
            view.widthAnchor.constraint(lessThanOrEqualToConstant: 200),
        ])
        var sizes: [CGSize] = []
        for source in ["Hi", "Hi there", "Hi there, this is a message that needs a few lines", "Hi"] {
            view.document = MarkdownDocument(parsing: source)
            stage.settle()
            #expect(view.frame.size == view.sizeThatFits(CGSize(width: view.frame.width, height: 0)) || source.count > 20)
            #expect(view.frame.height == view.controller.layout.size.height)
            sizes.append(view.frame.size)
        }
        #expect(sizes[0].width < sizes[1].width && sizes[1].width < sizes[2].width && sizes[2].width <= 200)
        #expect(sizes[1].height < sizes[2].height && sizes[3] == sizes[0])
    }

    @Test("A long paragraph does not enlarge the window")
    func aLongParagraphDoesNotEnlargeTheWindow() {
        let stage = TestStage(String(repeating: "Words that wrap. ", count: 200))
        #expect(stage.window.frame.width == 320 && stage.view.frame.width == 320)
        #expect(stage.view.frame.height == stage.view.controller.layout.size.height)
    }

    @Test("Other views can be aligned with the first line")
    func otherViewsCanBeAlignedWithTheFirstLine() {
        let stage = TestStage("", isScrolling: false)
        let view = MarkdownTextView()
        view.document = MarkdownDocument(parsing: "# Heading\n\nText")
        let label = NSTextField(labelWithString: "Label")
        let stack = NSStackView(views: [label, view])
        stack.alignment = .firstBaseline
        stack.frame = CGRect(x: 0, y: 0, width: 300, height: 200)
        stage.window.contentView?.addSubview(stack)
        stage.settle()
        let baselines = [label, view].map { $0.convert(CGPoint.zero, to: nil).y - $0.firstBaselineOffsetFromTop }
        #expect(view.firstBaselineOffsetFromTop > 10 && abs(baselines[0] - baselines[1]) <= 1)
    }
}
#endif
