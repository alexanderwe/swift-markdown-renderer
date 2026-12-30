#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct MarkdownViewSizeTests {
    // MARK: - Private Properties
    private nonisolated static let short = "Hello **world**"
    private nonisolated static let wrapping = String(repeating: "Some words that have to wrap. ", count: 10)

    /// Text is much larger on tvOS than on the other platforms.
    private static var twoLines: CGFloat { MarkdownTextView().controller.style.bodyFont.lineHeight * 2 }

    // MARK: - Methods
    @Test("A short message is only as wide as its text")
    func aShortMessageIsOnlyAsWideAsItsText() throws {
        let host = HostedView(MarkdownView(Self.short))
        let view = try #require(host.textView)
        #expect(view.bounds.width > 50 && view.bounds.width < 200)
        #expect(view.bounds.height > 10 && view.bounds.height < Self.twoLines)
        #expect(view.controller.layout.isComplete)
    }

    @Test("A long text wraps at the edge, and its view is high enough")
    func aLongTextWrapsAtTheEdge() throws {
        let host = HostedView(MarkdownView(Self.wrapping))
        let view = try #require(host.textView)
        #expect(view.bounds.width > 300 && view.bounds.width <= 400)
        #expect(abs(view.bounds.height - view.controller.layout.size.height) < 1)
        #expect(view.bounds.height > 60)
    }

    @Test("Text and Markdown need the same space", arguments: [short, wrapping])
    func textAndMarkdownNeedTheSameSpace(source: String) {
        func size(_ content: some View) -> CGSize {
            var result = CGSize.zero
            let host = HostedView(content.onGeometryChange(for: CGSize.self) { $0.size } action: { result = $0 })
            withExtendedLifetime(host) {}
            return result
        }
        let markdown = size(MarkdownView(source))
        let text = size(Text(LocalizedStringKey(source)))
        // The line height of a Text is rounded in another way.
        #expect(abs(markdown.width - text.width) <= 12, "\(markdown) \(text)")
        #expect(abs(markdown.height - text.height) <= text.height * 0.1 + 2, "\(markdown) \(text)")
    }

    @Test("The ideal width is the width without line breaks")
    func theIdealWidthIsTheWidthWithoutLineBreaks() throws {
        let view = MarkdownTextView()
        view.document = MarkdownDocument(parsing: Self.wrapping)
        let ideal = view.sizeThatFits(.unspecified)
        let wrapped = view.sizeThatFits(ProposedViewSize(width: 200, height: nil))
        #expect(ideal.width > 1000 && ideal.width < 5000)
        #expect(ideal.height < Self.twoLines)
        #expect(wrapped.width <= 200 && wrapped.height > 5 * ideal.height)
        #expect(view.sizeThatFits(.infinity) == ideal)

        let host = HostedView(ScrollView(.horizontal) { MarkdownView(Self.wrapping).fixedSize() })
        #expect(try #require(host.textView).bounds.width == ideal.width)
    }

    @Test("Long documents fill the width and answer other questions without a layout")
    func longDocumentsFillTheWidth() {
        let view = MarkdownTextView()
        view.document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: 200))
        #expect(view.document.textLength > 10000)
        #expect(view.sizeThatFits(ProposedViewSize(width: 350, height: 100)).width == 350)
        #expect(view.sizeThatFits(.infinity).width == .infinity)
        let ideal = view.sizeThatFits(.unspecified)
        #expect(ideal.width > 400 && ideal.width < 1500)
    }

    @Test("A proposal of zero is answered at once", arguments: [1, 200])
    func aProposalOfZeroIsAnsweredAtOnce(paragraphs: Int) {
        let view = MarkdownTextView()
        view.document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: paragraphs))
        let size = view.sizeThatFits(ProposedViewSize.zero)
        #expect(size.width == 0 && size.height > 0 && size.height < 40)
    }

    @Test("The rest of a stack goes to the Markdown")
    func theRestOfAStackGoesToTheMarkdown() throws {
        let host = HostedView(HStack(alignment: .top, spacing: 10) {
            Color.blue.frame(width: 40, height: 40)
            MarkdownView(Self.wrapping)
            Color.blue.frame(width: 50, height: 40)
        })
        let view = try #require(host.textView)
        #expect(view.bounds.width > 200 && view.bounds.width <= 290)
        #expect(abs(view.bounds.height - view.controller.layout.size.height) < 1)
    }

    @Test("Rows of lazy stacks and lists are as high as their text")
    func rowsOfLazyStacksAndListsAreAsHighAsTheirText() async {
        let sources = (0 ..< 30).map { index in String(repeating: "Row \(index) with text. ", count: index % 5 * 6 + 1) }
        let lazyStack = HostedView(ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(sources, id: \.self) { MarkdownView($0) }
            }
        })
        let list = HostedView(List(sources, id: \.self) { MarkdownView($0) })
        await list.wait { list.textViews.count > 2 }
        for views in [lazyStack.textViews, list.textViews] {
            #expect(views.count > 2 && views.count < 30)
            for view in views {
                #expect(abs(view.bounds.height - view.controller.layout.size.height) < 1)
            }
        }
    }

    @Test("A long lazy stack only creates the rows that are visible, also at its end")
    func aLongLazyStackOnlyCreatesVisibleRows() {
        final class Counter { var count = 0 }
        let counter = Counter()
        let document = MarkdownDocument(parsing: Self.short)
        let host = HostedView(
            ScrollView {
                LazyVStack {
                    ForEach(0 ..< 5000) { _ in
                        counter.count += 1
                        return MarkdownView(document)
                    }
                }
            }
            .defaultScrollAnchor(.bottom),
        )
        #expect(host.textViews.count > 5)
        #expect(counter.count < 500)
    }

    @Test("The size is correct after the rest was laid out in the background")
    func theSizeIsCorrectAfterTheRestWasLaidOut() async throws {
        let document = MarkdownDocument(parsing: TestDocuments.long(paragraphs: 3000))
        let host = HostedView(ScrollView { MarkdownView(document) })
        let view = try #require(host.textView)
        #expect(!view.controller.layout.isComplete)
        let estimate = view.bounds.height
        await host.wait { view.controller.layout.isComplete && abs(view.bounds.height - view.controller.layout.size.height) < 1 }
        #expect(abs(view.bounds.height - view.controller.layout.size.height) < 1)
        #expect(view.bounds.height != estimate)
    }

    @Test("The view grows with a source that is still arriving")
    func theViewGrowsWithItsSource() throws {
        let host = HostedView(ScrollView { MarkdownView("", isComplete: false) })
        let view = try #require(host.textView)
        #expect(view.bounds.size == .zero)
        host.content = ScrollView { MarkdownView("Hello", isComplete: false) }
        let height = view.bounds.height
        #expect(height > 10)
        host.content = ScrollView { MarkdownView("Hello\n\nworld", isComplete: false) }
        #expect(host.textView === view)
        #expect(view.bounds.height > 2 * height)
        host.content = ScrollView { MarkdownView("Hello") }
        #expect(host.textView === view && view.bounds.height == height)
    }

    @Test("A fixed frame does not cause endless updates")
    func aFixedFrameDoesNotCauseEndlessUpdates() async throws {
        let host = HostedView(MarkdownView(Self.wrapping).frame(width: 150, height: 40))
        let view = try #require(host.textView)
        var changes = 0
        let finish = view.controller.didFinishLayoutChange
        view.controller.didFinishLayoutChange = {
            changes += 1
            finish?()
        }
        for _ in 0 ..< 10 {
            host.layOut()
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(changes == 0)
    }

    @Test("Views are released when they leave the screen")
    func viewsAreReleasedWhenTheyLeaveTheScreen() async {
        weak var view: MarkdownTextView?
        weak var controller: DocumentController?
        do {
            let host = HostedView(AnyView(MarkdownView(MarkdownDocument(parsing: TestDocuments.long(paragraphs: 2000)))))
            view = host.textView
            controller = view?.controller
            #expect(view != nil)
            host.content = AnyView(Color.clear)
            await host.wait { view == nil }
        }
        #expect(view == nil && controller == nil)
    }
}
#endif
