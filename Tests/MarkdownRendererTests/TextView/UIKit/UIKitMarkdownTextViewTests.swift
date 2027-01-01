#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitMarkdownTextViewTests {
    // MARK: Size
    @Test("A short message is narrower than the available width, a long one wraps")
    func aShortMessageIsNarrow() {
        let view = MarkdownTextView(frame: .zero)
        view.document = MarkdownDocument(parsing: "Hello")
        let short = view.sizeThatFits(CGSize(width: 300, height: 1000))
        #expect(short.width > 20 && short.width < 100)
        #expect(view.intrinsicContentSize == short)
        view.document = MarkdownDocument(parsing: String(repeating: "Hello world ", count: 20))
        let long = view.sizeThatFits(CGSize(width: 300, height: 1000))
        #expect(long.width <= 300 && long.height > 4 * short.height)
    }

    @Test("With Auto Layout the height follows from the width, and a bubble shrinks to fit")
    func autoLayoutHeightFollowsFromTheWidth() {
        let window = UIWindow.withoutScene()
        window.frame = CGRect(x: 0, y: 0, width: 400, height: 800)
        let view = MarkdownTextView(frame: .zero)
        view.translatesAutoresizingMaskIntoConstraints = false
        window.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: window.topAnchor),
            view.leadingAnchor.constraint(equalTo: window.leadingAnchor),
            view.widthAnchor.constraint(lessThanOrEqualToConstant: 250),
        ])
        window.isHidden = false
        view.document = MarkdownDocument(parsing: "Short")
        window.layoutIfNeeded()
        #expect(view.bounds.width < 100 && view.bounds.height == view.controller.layout.size.height)
        view.document = MarkdownDocument(parsing: String(repeating: "Hello world ", count: 20))
        window.layoutIfNeeded()
        #expect(view.bounds.width == 250 && view.bounds.height == view.controller.layout.size.height)
    }

    @Test("SwiftUI learns the real width when the first answer was an estimate")
    func swiftUILearnsTheRealWidth() async {
        // An estimate does not know that these letters are narrow. The numbers keep a repeated test from finding them in the
        // cache.
        let start = Int.random(in: 100_000 ..< 900_000)
        let source = (start ..< start + 3000).map { "\($0) " + String(repeating: "i", count: 55) }.joined(separator: "\n\n")
        let view = MarkdownTextView(frame: .zero)
        view.font = .systemFont(ofSize: 17)
        view.document = MarkdownDocument(parsing: source)
        let window = UIWindow.withoutScene()
        window.frame = CGRect(x: 0, y: 0, width: 400, height: 600)
        window.rootViewController = UIHostingController(rootView: ScrollView { SizedView(view: view) }.ignoresSafeArea())
        window.isHidden = false
        window.layoutIfNeeded()
        #expect(!view.controller.layout.isComplete && view.bounds.width == 400)
        // The size can change more than once until the whole document is laid out.
        for _ in 0 ..< 3000 where !view.controller.layout.isComplete || view.bounds.size != view.controller.layout.size {
            try? await Task.sleep(for: .milliseconds(10))
            window.layoutIfNeeded()
        }
        #expect(view.bounds.width < 350 && view.bounds.size == view.controller.layout.size)
    }

    @Test("Many short lines are as wide as the longest one, however long the text is")
    func manyShortLinesAreNarrow() {
        let view = MarkdownTextView(frame: .zero)
        view.document = MarkdownDocument(parsing: "```\n" + (0 ..< 60).map { "line \($0)\n" }.joined() + "```")
        #expect(view.intrinsicContentSize.width < 200)
        view.document = MarkdownDocument(parsing: String(repeating: "word ", count: 100))
        #expect(view.intrinsicContentSize.width > 2000)
    }

    // MARK: Traits
    @Test("The text follows the preferred size, but not with a font of its own")
    func theTextFollowsThePreferredSize() {
        let host = HostedTextView("Hello")
        let size = host.textView.controller.style.bodyFont.pointSize
        host.textView.traitOverrides.preferredContentSizeCategory = .accessibilityExtraExtraExtraLarge
        host.window.layoutIfNeeded()
        #expect(host.textView.controller.style.bodyFont.pointSize > 1.5 * size)
        host.textView.font = .systemFont(ofSize: 11)
        #expect(host.textView.controller.style.bodyFont.pointSize == 11)
        host.textView.font = nil
        #expect(host.textView.controller.style.bodyFont.pointSize > 1.5 * size)
    }

    @Test("Changing traits keeps the theme, and a style that SwiftUI has set")
    func changingTraitsKeepsTheStyle() {
        let host = HostedTextView("Hello")
        host.textView.lineSpacing = 7
        host.textView.traitOverrides.preferredContentSizeCategory = .extraExtraLarge
        host.window.layoutIfNeeded()
        #expect(host.textView.lineSpacing == 7)

        var style = RenderStyle(dynamicTypeSize: .accessibility2)
        style.layoutDirection = .rightToLeft
        host.textView.font = .systemFont(ofSize: 20)
        host.textView.updateStyle { $0 = style }
        host.textView.traitOverrides.preferredContentSizeCategory = .extraSmall
        host.window.layoutIfNeeded()
        #expect(host.textView.controller.style == style)
    }

    @Test("Right-to-left interfaces align the text to the right")
    func rightToLeftInterfaces() {
        let host = HostedTextView("Hello")
        host.textView.traitOverrides.layoutDirection = .rightToLeft
        host.window.layoutIfNeeded()
        #expect(host.textView.controller.style.layoutDirection == .rightToLeft)
    }

    @Test("Light, dark and tint changes do not lay out again")
    func colorChangesDoNotLayOutAgain() {
        let host = HostedTextView("Hello [link](https://example.com)")
        var changes = 0
        let didChangeLayout = host.textView.controller.didChangeLayout
        host.textView.controller.didChangeLayout = { previous in
            changes += 1
            didChangeLayout?(previous)
        }
        host.window.overrideUserInterfaceStyle = .dark
        host.window.tintColor = .red
        host.window.layoutIfNeeded()
        #expect(changes == 0)
        #expect(host.textView.renderer.environment.tint == .red)
    }

    // MARK: Scrolling
    @Test("Only the text near the visible area has layers, wherever it is scrolled")
    func onlyVisibleTextHasLayers() async {
        let host = HostedTextView(TestDocuments.long(paragraphs: 1000))
        #expect(host.textView.bounds.height > 20000)
        for y in [0, 5000, 20000, 1000] as [CGFloat] {
            host.scroll(to: y)
            // On a busy machine, the time on the main thread is too short for everything.
            let visible = CGRect(x: 0, y: y, width: 400, height: 600)
            await host.wait {
                let layout = host.textView.controller.layout
                return layout.units[layout.unitIndices(in: visible)].allSatisfy { $0.content != nil }
            }
            let renderer = host.textView.renderer
            let frames = renderer.visibleLayers.map { $0.convert($0.bounds, to: renderer.layer) }
            #expect(!frames.isEmpty && frames.count < 80)
            #expect(frames.allSatisfy { $0.maxY > host.scrollView.contentOffset.y - 600 })
            #expect(frames.allSatisfy { $0.minY < host.scrollView.contentOffset.y + 1300 })
        }
    }

    @Test("The text on screen stays in place when the heights above it become known")
    func theTextOnScreenStaysInPlace() async throws {
        let host = HostedTextView(TestDocuments.long(paragraphs: 3000))
        #expect(!host.textView.controller.layout.isComplete)
        host.scroll(to: host.scrollView.contentSize.height / 2)
        let layout = host.textView.controller.layout
        let index = try #require(layout.unitIndex(closestTo: host.scrollView.contentOffset.y))
        let distance = layout.units[index].frame.minY - host.scrollView.contentOffset.y
        await host.wait { host.textView.controller.layout.isComplete }
        let completed = host.textView.controller.layout
        #expect(completed.isComplete && completed.units[index].frame.minY != layout.units[index].frame.minY)
        #expect(abs(completed.units[index].frame.minY - host.scrollView.contentOffset.y - distance) < 0.5)
    }

    @Test("The layout ends in a scroll view that keeps a position of its own", arguments: [false, true])
    func theLayoutEndsInAScrollViewWithItsOwnPosition(resetsAtOnce: Bool) async throws {
        let scrollView = StubbornScrollView()
        scrollView.resetsAtOnce = resetsAtOnce
        let host = HostedTextView(Self.sourceWithWrongEstimates(resetsAtOnce ? "one" : "two"), in: scrollView)
        host.scroll(to: scrollView.contentSize.height / 2)
        for _ in 0 ..< 25 {
            // The text above gets its real height after every frame.
            try await Task.sleep(for: .milliseconds(3))
            host.window.layoutIfNeeded()
            let position = scrollView.contentOffset.y - 180
            scrollView.position = position
            host.scroll(to: position)
            #expect(scrollView.resetCount < StubbornScrollView.limit)
        }
    }

    @Test("The text on screen also stays in place if the scroll view moves its content later")
    func theTextOnScreenStaysInPlaceAfterLateMovements() async throws {
        let scrollView = LateScrollView()
        let host = HostedTextView(Self.sourceWithWrongEstimates("three"), in: scrollView)
        host.scroll(to: scrollView.contentSize.height / 2)
        let layout = host.textView.controller.layout
        let index = try #require(layout.unitIndex(closestTo: scrollView.contentOffset.y))
        let distance = layout.units[index].frame.minY - scrollView.contentOffset.y
        scrollView.height = scrollView.contentSize.height
        await host.wait { host.textView.controller.layout.isComplete }
        #expect(scrollView.hasMoved)
        #expect(abs(host.textView.controller.layout.units[index].frame.minY - scrollView.contentOffset.y - distance) < 0.5)
    }

    /// Text whose estimated heights are always replaced by others.
    ///
    /// - Parameter word: Has to be another one for every test, or the real heights are already in the cache.
    private static func sourceWithWrongEstimates(_ word: String) -> String {
        (0 ..< 2500).map { "\(word) \($0) " + String(repeating: "`code` ", count: 3 + $0 * 7 % 60) }.joined(separator: "\n\n")
    }

    // MARK: Streaming
    @Test("New text appears frame by frame, and nothing runs afterwards")
    func newTextAppearsFrameByFrame() async {
        let host = HostedTextView("Hello")
        host.textView.streamingAnimation = .fade(duration: 0.1)
        host.textView.setDocument(MarkdownDocument(parsing: "Hello world"), animated: true)
        host.window.layoutIfNeeded()
        #expect(host.textView.isAnimating)
        await host.wait { !host.textView.isAnimating }
        #expect(!host.textView.isAnimating)

        host.textView.setDocument(MarkdownDocument(parsing: "Hello world again"), animated: true)
        host.window.layoutIfNeeded()
        #expect(host.textView.isAnimating)
        host.scrollView.removeFromSuperview()
        #expect(!host.textView.isAnimating)
    }

    @Test("The animation does not keep a view alive, and ends with it")
    func theAnimationEndsWithTheView() async throws {
        let displayLink = UIKitDisplayLink()
        var owner: NSObject? = NSObject()
        try displayLink.start(for: #require(owner))
        #expect(displayLink.isRunning)
        owner = nil
        for _ in 0 ..< 200 where displayLink.isRunning {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(!displayLink.isRunning)
    }

    // MARK: Scrolling
    @Test("An animation to a range stops as soon as somebody touches the scroll view")
    func aTouchStopsTheAnimation() throws {
        final class TouchableScrollView: UIScrollView {
            var isTouched = false
            override var isTracking: Bool { isTouched }
        }
        let scrollView = TouchableScrollView()
        let host = HostedTextView(TestDocuments.long(paragraphs: 200) + "\n\nThe needle.", in: scrollView)
        let range = (host.textView.document.text as NSString).range(of: "needle")
        var calls = 0
        host.textView.scrollToRange(range, animated: true) { calls += 1 }
        let animation = try #require(host.textView.scrollRequest?.animation)
        let start = CACurrentMediaTime()
        animation.update(at: start)
        animation.update(at: start + 0.1)
        scrollView.isTouched = true
        let position = scrollView.contentOffset.y
        animation.update(at: start + 0.2)
        #expect(calls == 1 && host.textView.scrollRequest == nil && scrollView.contentOffset.y == position)
    }

    // MARK: Links
    @Test("The delegate decides about links, and unusual ones do not crash")
    func theDelegateDecidesAboutLinks() {
        let host = HostedTextView("[a](https://example.com) [b](foo/bar) [c](<ht tp://%%>) [d]()")
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        for destination in ["https://example.com", "foo/bar", "ht tp://%%", ""] {
            host.textView.open(UnitLink(destination: destination, range: NSRange(location: 0, length: 1)))
        }
        #expect(delegate.urls.first?.absoluteString == "https://example.com")
        #expect(delegate.urls.contains { $0.relativeString == "foo/bar" })
        // The standard answer is no.
        final class SilentDelegate: MarkdownTextViewDelegate {}
        #expect(delegate.urls.allSatisfy { !SilentDelegate().markdownTextView(host.textView, shouldOpen: $0) })
        host.textView.delegate = nil
        #expect(delegate.urls.allSatisfy { !host.textView.shouldOpen($0) })
    }
}

private struct SizedView: UIViewRepresentable {
    // MARK: - Public Properties
    let view: MarkdownTextView

    // MARK: - Methods
    func makeUIView(context _: Context) -> MarkdownTextView { view }
    func updateUIView(_: MarkdownTextView, context _: Context) {}
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: MarkdownTextView, context _: Context) -> CGSize? {
        uiView.sizeThatFits(CGSize(width: proposal.width ?? .infinity, height: .infinity))
    }
}

/// Always returns to the same position, like some chats that keep the first visible message in place.
private final class StubbornScrollView: UIScrollView {
    // MARK: - Public Properties
    /// Without a limit, a test would never end instead of failing.
    static let limit = 50

    var position: CGFloat? {
        didSet { resetCount = 0 }
    }

    /// Whether it reacts to a movement during the layout of its content, and not in its own next layout.
    var resetsAtOnce = false
    private(set) var resetCount = 0

    override var contentOffset: CGPoint {
        didSet {
            guard resetsAtOnce, reset() else { return }
            layoutIfNeeded()
        }
    }

    // MARK: - Methods
    override func layoutSubviews() {
        super.layoutSubviews()
        reset()
    }

    @discardableResult
    private func reset() -> Bool {
        guard let position, contentOffset.y != position, resetCount < Self.limit else { return false }
        resetCount += 1
        contentOffset.y = position
        return true
    }
}

/// Moves its content after it got a new height, but only after the text view was laid out, like a collection view.
private final class LateScrollView: UIScrollView {
    // MARK: - Public Properties
    var height: CGFloat?
    private(set) var hasMoved = false

    // MARK: - Methods
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let height, contentSize.height != height, !hasMoved else { return }
        hasMoved = true
        for view in subviews { view.layoutIfNeeded() }
        contentOffset.y += 1000
    }
}
#endif
