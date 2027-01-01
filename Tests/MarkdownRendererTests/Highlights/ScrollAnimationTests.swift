#if !os(watchOS)
import MarkdownRendererCore
import QuartzCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ScrollAnimationTests {
    private struct Content: View {
        // MARK: - Public Properties
        let document: MarkdownDocument
        var target: Binding<NSRange?> = .constant(nil)

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                VStack(spacing: 0) {
                    Color.green.frame(height: 300)
                    MarkdownView(document).font(.system(size: 17)).markdownScrollTarget(target)
                    Color.green.frame(height: 300)
                }
            }
        }
    }

    @Observable
    final class Model {
        var target: NSRange?
    }

    // MARK: - Private Properties
    private static let size = CGSize(width: 400, height: 600)

    /// A long text whose heights are estimated at first, with something to find at several places.
    private static let document = MarkdownDocument(
        parsing: (0 ..< 6)
            .map { "\(TestDocuments.long(paragraphs: 400))\n\nThe needle\($0) is here. It has a neighbor\($0)." }
            .joined(separator: "\n\n"),
    )

    // MARK: - Methods
    private func host(_ content: Content = Content(document: document)) throws -> (HostedView<Content>, MarkdownTextView) {
        let host = HostedView(content, size: Self.size)
        let view = try #require(host.textView)
        // Nobody can see the windows of tests, and nothing would be animated there.
        view.controller.attachments.isWindowVisible = { true }
        return (host, view)
    }

    private func range(of text: String) -> NSRange {
        (Self.document.text as NSString).range(of: text)
    }

    private func minY(of range: NSRange, in host: HostedView<Content>) throws -> CGFloat {
        let view = try #require(host.textView)
        return try #require(view.controller.layout.textRects(for: range).first).minY + host.frame(of: view).minY
    }

    /// Shows the frames of an animation without waiting for the screen, and returns where the range is in each of them.
    private func frames(
        of range: NSRange,
        in host: HostedView<Content>,
        afterFrame: (Int) throws -> Void = { _ in },
    ) throws -> [CGFloat] {
        let view = try #require(host.textView)
        let start = CACurrentMediaTime()
        var positions = try [minY(of: range, in: host)]
        for index in 0 ..< 100 {
            guard let animation = view.scrollRequest?.animation else { break }
            animation.update(at: start + Double(index) / 60)
            host.layOut()
            try positions.append(minY(of: range, in: host))
            let layout = view.controller.layout
            let visible = view.visibleArea(afterScrollingBy: 0)
            #expect(
                layout.units[layout.unitIndices(in: visible)].allSatisfy { $0.content != nil },
                "Frame \(index) has estimates.",
            )
            try afterFrame(index)
        }
        #expect(view.scrollRequest?.animation == nil)
        return positions
    }

    /// Whether the positions only change in one direction.
    private func isMonotonic(_ positions: [CGFloat]) -> Bool {
        let steps = zip(positions, positions.dropFirst()).map { $1 - $0 }
        return steps.allSatisfy { $0 <= 0.5 } || steps.allSatisfy { $0 >= -0.5 }
    }

    @Test("An animation moves in one direction, begins close to its end and ends where a jump does")
    func endsWhereAJumpDoes() throws {
        let (jumping, jumpingView) = try host()
        let (animated, animatedView) = try host()
        for name in ["needle5", "needle0", "neighbor0", "needle3", "needle2"] {
            let range = range(of: name)
            jumpingView.scrollRangeToVisible(range)
            jumping.layOut()
            animatedView.scrollRangeToVisible(range, animated: true)
            let isNeighbor = name.hasPrefix("neighbor")
            // Both are on the same line, so nothing has to move.
            #expect((animatedView.scrollRequest?.animation == nil) == isNeighbor, "\(name)")
            guard !isNeighbor else { continue }
            let positions = try frames(of: range, in: animated)
            #expect(positions.count > 10 && isMonotonic(positions), "\(name): \(positions)")
            let (first, last) = try (#require(positions.first), #require(positions.last))
            #expect((100 ... Self.size.height + 1).contains(abs(first - last)), "\(name): \(first) to \(last)")
            #expect(try abs(last - minY(of: range, in: jumping)) <= 1, "\(name)")
        }
    }

    @Test("Real heights above the text do not change where it goes")
    func followsTheTarget() throws {
        // Another test with the same text could have laid it out already, and then there are no estimates.
        let paragraphs = (0 ..< 1000).map { "Paragraph \($0) is only here. " + String(repeating: "word ", count: 10 + $0 % 50) }
        let document = MarkdownDocument(parsing: paragraphs.joined(separator: "\n\n") + "\n\nThe needle.\n\nThe end.")
        let (host, view) = try host(Content(document: document))
        let range = (document.text as NSString).range(of: "needle")
        view.scrollRangeToVisible(range, animated: true)
        var replacedEstimates = 0
        let positions = try frames(of: range, in: host) { index in
            guard index % 4 == 1 else { return }
            let layout = view.controller.layout
            let estimated = layout.units.firstIndex { $0.content == nil }
            guard let estimated, layout.units[estimated].frame.minY < view.visibleArea(afterScrollingBy: 0).minY else { return }
            replacedEstimates += 1
            view.controller.showArea(layout.units[estimated].frame.insetBy(dx: 0, dy: -1000))
            host.layOut()
        }
        #expect(replacedEstimates > 0)
        #expect(isMonotonic(positions), "\(positions)")
        #expect(try (0 ... Self.size.height).contains(#require(positions.last)))
    }

    @Test("There is no animation with reduced motion, or if nobody can see the window")
    func jumpsIfNobodyWantsAnAnimation() throws {
        for reducesMotion in [true, false] {
            let (host, view) = try host()
            view.accessibilityPreferences.reducesMotion = reducesMotion
            view.controller.attachments.isWindowVisible = { reducesMotion }
            view.scrollRangeToVisible(range(of: "needle2"), animated: true)
            #expect(view.scrollRequest?.animation == nil)
            host.layOut()
            #expect(try (0 ... Self.size.height).contains(minY(of: range(of: "needle2"), in: host)))
        }
    }

    @Test("A new request takes the place of a running animation")
    func aNewRequestReplacesAnAnimation() throws {
        let (host, view) = try host()
        var calls: [String] = []
        view.scrollToRange(range(of: "needle1"), animated: true) { calls.append("first") }
        let first = try #require(view.scrollRequest?.animation)
        first.update(at: CACurrentMediaTime())
        view.scrollToRange(range(of: "needle2"), animated: true) { calls.append("second") }
        let position = try minY(of: range(of: "needle2"), in: host)
        // The old one does not move anything anymore.
        first.update(at: CACurrentMediaTime() + 0.1)
        #expect(try minY(of: range(of: "needle2"), in: host) == position)
        _ = try frames(of: range(of: "needle2"), in: host)
        #expect(calls.allSatisfy { $0 == "second" })
        #expect(try (0 ... Self.size.height).contains(minY(of: range(of: "needle2"), in: host)))
    }

    @Test("If the view leaves its window, the text is visible as soon as it returns")
    func leavingTheWindowEndsAnAnimation() throws {
        let (_, view) = try host()
        view.scrollRangeToVisible(range(of: "needle1"), animated: true)
        #expect(view.scrollRequest?.animation != nil)
        view.removeFromSuperview()
        #expect(view.scrollRequest != nil && view.scrollRequest?.animation == nil && view.scrollRequest?.isAnimated == false)
    }

    // MARK: SwiftUI
    @Test("A target that is set within withAnimation is animated, and stays until the end", arguments: [true, false])
    func targetsCanBeAnimated(isAnimated: Bool) async throws {
        let model = Model()
        let (host, view) = try host(Content(document: Self.document, target: Binding { model.target } set: { model.target = $0 }))
        let range = range(of: "needle3")
        withAnimation(isAnimated ? .default : nil) { model.target = range }
        // The display link of some platforms also works in tests, so the animation can be over at any time.
        var wasAnimated = false
        await host.wait {
            if let animation = view.scrollRequest?.animation {
                wasAnimated = true
                #expect(model.target == range)
                animation.update(at: CACurrentMediaTime())
            }
            return model.target == nil
        }
        #expect(model.target == nil && wasAnimated == isAnimated)
        #expect(try (0 ... Self.size.height).contains(minY(of: range, in: host)))
    }

    #if canImport(AppKit) && !targetEnvironment(macCatalyst)
    @Test("The animation stops as soon as somebody scrolls, and does not come back")
    func stopsWhenSomebodyScrolls() throws {
        let (host, view) = try host()
        var calls = 0
        view.scrollToRange(range(of: "needle1"), animated: true) { calls += 1 }
        let animation = try #require(view.scrollRequest?.animation)
        let start = CACurrentMediaTime()
        animation.update(at: start)
        animation.update(at: start + 0.1)
        let scrollView = try #require(view.enclosingScrollView)
        NotificationCenter.default.post(name: NSScrollView.didLiveScrollNotification, object: scrollView)
        #expect(calls == 1 && view.scrollRequest == nil)
        let position = scrollView.contentView.bounds.minY
        animation.update(at: start + 0.2)
        host.layOut()
        #expect(scrollView.contentView.bounds.minY == position)
    }
    #endif
}
#endif
