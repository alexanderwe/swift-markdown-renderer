#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// What is on screen after something in the text has changed its height.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ScrollPositionTests {
    enum Container: CaseIterable {
        /// One long text, such as an article.
        case singleView
        /// A conversation whose last message is longer than the screen.
        case lazyStack
        /// A long text with an input field below it.
        case inset
    }

    /// Changes the height of all blocks at once.
    @Observable
    final class Model {
        var height: CGFloat = 60
    }

    /// A view of its own, because SwiftUI only observes the model in a `body`.
    private struct Block: View {
        let model: Model

        var body: some View { Color.orange.frame(height: model.height) }
    }

    private struct Page: View {
        // MARK: - Public Properties
        let source: String
        let model: Model
        var container = Container.singleView
        var anchor: UnitPoint?
        var loader: (any MarkdownImageLoader)?

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                if container == .lazyStack {
                    LazyVStack(alignment: .leading, spacing: 16) {
                        Text("A question")
                        Text("Another question")
                        text
                    }
                } else {
                    text
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if container == .inset { Color.gray.frame(height: 50) }
            }
            .defaultScrollAnchor(anchor)
        }

        private var text: some View {
            MarkdownView(source)
                .markdownBlockView(for: .codeBlock(language: "a")) { _ in Block(model: model) }
                .markdownImageLoader(loader)
                .font(.system(size: 17))
        }
    }

    // MARK: - Private Properties
    #if os(visionOS)
    private static let isVisionOS = true
    #else
    private static let isVisionOS = false
    #endif
    private static let paragraph = String(repeating: "Some words in a paragraph. ", count: 12)
    private static let blocks = Array(repeating: "\(paragraph)\n\n```a\n1\n```", count: 12).joined(separator: "\n\n")

    // MARK: - Methods
    /// Lets the page react to a change, and gives it the time to do something wrong afterwards.
    private func settle(_ host: HostedView<Page>, until condition: () -> Bool) async {
        await host.wait(until: condition)
        for _ in 0 ..< 20 {
            host.layOut()
            try? await Task.sleep(for: .milliseconds(5))
        }
    }

    // MARK: Pages that start at their end
    @Test("A page that is kept at its end stays there when its blocks change their height", arguments: Container.allCases, [
        250, 20,
    ])
    func staysAtTheEnd(container: Container, height: CGFloat) async throws {
        let model = Model()
        let host = HostedView(Page(source: Self.blocks, model: model, container: container, anchor: .bottom))
        await settle(host) { host.page?.isScrollable == true }
        let before = try #require(host.page)
        #expect(abs(before.distanceToEnd) < 1)

        model.height = height
        await settle(host) { host.page?.height != before.height }
        let after = try #require(host.page)
        #expect(after.height != before.height)
        // The lazy stack gets much too high there, even if it only contains views of SwiftUI. The position is wrong as well,
        // whether or not this library corrects it. The test fails as soon as this is no longer the case.
        withKnownIssue("A lazy stack on visionOS 27.3 loses its end when its last row grows") {
            #expect(abs(after.distanceToEnd) < 1)
        } when: {
            Self.isVisionOS && container == .lazyStack && after.height > before.height
        }
    }

    @Test("A page that is kept at its end stays there when its images arrive")
    func staysAtTheEndWithImages() async throws {
        let source = (0 ..< 12).map { "\(Self.paragraph)\n\n![An image](https://example.com/end-\($0).png)" }
        let loader = StubImageLoader(delay: .milliseconds(100), size: CGSize(width: 200, height: 250))
        let page = Page(source: source.joined(separator: "\n\n"), model: Model(), anchor: .bottom, loader: loader)
        let host = HostedView(page)
        let before = try #require(host.page)
        await settle(host) { (host.page?.height ?? 0) > before.height }
        let after = try #require(host.page)
        #expect(after.height > before.height)
        #expect(abs(after.distanceToEnd) < 1)
    }

    @Test("A long text that is kept at its end stays there when its heights become known")
    func staysAtTheEndOfALongText() async throws {
        let source = TestDocuments.long(paragraphs: 3000)
        let host = HostedView(Page(source: source, model: Model(), anchor: .bottom))
        await settle(host) { host.page?.isScrollable == true && host.textView?.controller.layout.isComplete == true }
        #expect(host.textView?.controller.layout.isComplete == true)
        #expect(try abs(#require(host.page).distanceToEnd) < 1)
    }

    // MARK: Text that stays in place
    /// Scrolls until a block is just above the visible area, changes the height of all blocks, and expects the same text at the
    /// top of the screen.
    private func expectTextInPlace(
        _ host: HostedView<Page>,
        model: Model,
        scroll: (CGFloat) -> Void,
    ) async throws {
        let view = try #require(host.textView)
        let blocks = view.controller.layout.units.indices.filter { !$0.isMultiple(of: 2) }
        scroll(view.controller.layout.units[blocks[blocks.count / 2]].frame.maxY + 10)
        await settle(host) { true }

        let layout = view.controller.layout
        let top = -host.frame(of: view).minY
        let index = try #require(layout.units.firstIndex { $0.frame.maxY > top })
        let distance = layout.units[index].frame.minY - top
        model.height = 250
        await settle(host) { view.controller.layout.size != layout.size }
        let position = view.controller.layout.units[index].frame.minY
        #expect(position > layout.units[index].frame.minY + 100)
        #expect(abs(position + host.frame(of: view).minY - distance) < 1)
    }

    @Test("The text on screen stays in place when a block above it gets higher", arguments: [false, true])
    func theTextStaysInPlace(isAtEnd: Bool) async throws {
        let model = Model()
        let host = HostedView(Page(source: Self.blocks, model: model))
        await settle(host) { host.page?.isScrollable == true }
        try await expectTextInPlace(host, model: model) { host.scrollPage(to: isAtEnd ? .infinity : $0) }
    }

    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    @Test("The text also stays in place after somebody has scrolled away from the end of the page")
    func theTextStaysInPlaceAfterScrollingAway() async throws {
        let model = Model()
        let host = HostedView(Page(source: Self.blocks, model: model, anchor: .bottom))
        await settle(host) { host.page?.isScrollable == true }
        let scrollView = try #require(host.textView?.enclosingScrollView)
        try await expectTextInPlace(host, model: model) { position in
            // SwiftUI keeps the page at its end until somebody scrolls. Real events do not arrive while the screen is locked.
            let center = NotificationCenter.default
            center.post(name: NSScrollView.willStartLiveScrollNotification, object: scrollView)
            host.scrollPage(to: position)
            center.post(name: NSScrollView.didLiveScrollNotification, object: scrollView)
            center.post(name: NSScrollView.didEndLiveScrollNotification, object: scrollView)
        }
    }
    #endif
}

/// The position of a scroll view.
private struct ScrolledPage {
    // MARK: - Public Properties
    let height: CGFloat
    /// The height that is not covered by bars.
    let visibleHeight: CGFloat
    /// How far the page can still be scrolled. Negative if there is empty space below it.
    let distanceToEnd: CGFloat

    var isScrollable: Bool { height > visibleHeight }
}

extension HostedView {
    // MARK: - Private Properties
    fileprivate var page: ScrolledPage? {
        #if canImport(UIKit)
        guard let scrollView = textView?.scrollObserver.verticalScrollView else { return nil }
        let (height, insets) = (scrollView.contentSize.height, scrollView.adjustedContentInset)
        let position = scrollView.bounds
        #else
        guard let scrollView = textView?.enclosingScrollView, let content = scrollView.documentView else { return nil }
        let (height, insets) = (content.frame.height, scrollView.contentInsets)
        let position = scrollView.contentView.bounds
        #endif
        return ScrolledPage(
            height: height,
            visibleHeight: position.height - insets.top - insets.bottom,
            distanceToEnd: height + insets.bottom - position.maxY,
        )
    }

    // MARK: - Methods
    /// Scrolls to a position, but not beyond the end of the page.
    fileprivate func scrollPage(to position: CGFloat) {
        #if canImport(UIKit)
        guard let page, let scrollView = textView?.scrollObserver.verticalScrollView else { return }
        scrollView.contentOffset.y = min(position, scrollView.contentOffset.y + page.distanceToEnd)
        #else
        guard let page, let scrollView = textView?.enclosingScrollView else { return }
        let end = scrollView.contentView.bounds.minY + page.distanceToEnd
        scrollView.contentView.scroll(to: CGPoint(x: 0, y: min(position, end)))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        #endif
        layOut()
    }
}
#endif
