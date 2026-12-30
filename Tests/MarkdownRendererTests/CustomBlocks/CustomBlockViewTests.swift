#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Views of the app in a ``MarkdownView``.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct CustomBlockViewTests {
    /// Changes the view of a block, and knows what it was shown with.
    @Observable
    final class Model {
        var height: CGFloat = 80
        @ObservationIgnored var blocks: [MarkdownCustomBlock<MarkdownCodeBlock>] = []
        @ObservationIgnored var environmentValues: [String] = []
        @ObservationIgnored var layoutDirection: LayoutDirection?
        /// How often the state of a view was created.
        @ObservationIgnored var appearances = 0
    }

    private struct Diagram: View {
        // MARK: - Environment Properties
        @Environment(\.testValue) private var environmentValue
        @Environment(\.layoutDirection) private var layoutDirection

        // MARK: - State Properties
        @State private var hasAppeared = false

        // MARK: - Public Properties
        let block: MarkdownCustomBlock<MarkdownCodeBlock>
        let model: Model

        // MARK: - Subviews
        var body: some View {
            model.blocks.append(block)
            model.environmentValues.append(environmentValue)
            model.layoutDirection = layoutDirection
            return Color.orange.frame(width: 120, height: model.height)
                .onAppear { model.appearances += hasAppeared ? 0 : 1 }
        }
    }

    private func content(_ source: String, _ model: Model, isComplete: Bool = true, value: String = "") -> some View {
        MarkdownView(source, isComplete: isComplete)
            .markdownBlockView(for: .codeBlock(language: "a")) { Diagram(block: $0, model: model) }
            .environment(\.testValue, value)
            .font(.system(size: 17))
    }

    private func units(_ host: HostedView<some View>) -> [LayoutUnit] {
        host.textView?.controller.layout.units ?? []
    }

    @Test("Shows the view instead of the block, with the environment around the text")
    func showsTheViewWithItsEnvironment() throws {
        let model = Model()
        let host = HostedView(content("Before\n\n```A\n1\n2\n```\n\nAfter", model, value: "one"))
        #expect(units(host).map(\.frame.height)[1] == 80)
        #expect(model.blocks.last?.content.code == "1\n2" && Set(model.environmentValues) == ["one"])
        let view = try #require(host.textView?.customBlockViews.first)
        #expect(view.frame == units(host)[1].frame && view.superview === host.textView)

        host.content = content("Before\n\n```A\n1\n2\n```\n\nAfter", model, value: "two")
        #expect(model.environmentValues.last == "two")
    }

    @Test("The text below follows when a view changes its size")
    func theTextFollowsAChangedSize() async {
        let model = Model()
        let host = HostedView(content("Before\n\n```a\n1\n```\n\nAfter", model))
        let previous = units(host).map(\.frame)
        let height = host.textView?.frame.height ?? 0
        model.height = 200
        await host.wait { units(host)[1].frame.height == 200 }
        #expect(units(host)[1].frame.height == 200 && units(host)[0].frame == previous[0])
        #expect(units(host)[2].frame.minY == previous[2].minY + 120)
        #expect(host.textView?.frame.height == height + 120)
    }

    @Test("A view keeps its state while its block grows, but not for another message")
    func aViewKeepsItsState() async {
        let model = Model()
        let host = HostedView(content("```a\n1", model, isComplete: false))
        await host.wait { model.appearances == 1 }
        for source in ["```a\n1\n2", "```a\n1\n2\n```", "```a\n1\n2\n```\n\nText"] {
            host.content = content(source, model, isComplete: false)
        }
        await host.wait { model.blocks.last?.isComplete == true }
        #expect(model.appearances == 1)
        #expect(model.blocks.last?.content.code == "1\n2" && model.blocks.last?.isComplete == true)
        #expect(model.blocks.first?.isComplete == false)

        host.content = content("```a\nother\n```", model)
        await host.wait { model.appearances == 2 }
        #expect(model.appearances == 2 && model.blocks.last?.content.code == "other")
    }

    @Test("Only the chosen element has a view, and all other HTML stays text")
    func otherHTMLStaysText() {
        // The last paragraph is the widest one, so the width does not depend on the other view.
        let source = "<details>\nA\n</details>\n\n<video></video>\n\nPress <kbd>Command</kbd> and <kbd>C</kbd> to copy"
        let usual = HostedView(MarkdownView(source).font(.system(size: 17)))
        #expect(usual.textView?.customBlockViews.isEmpty == true && usual.textView?.document.text
            .contains("<video></video>") == true)
        let host = HostedView(MarkdownView(source).font(.system(size: 17)).markdownBlockView(for: .html(element: "video")) { _ in
            Color.orange.frame(width: 120, height: 80)
        })
        #expect(host.textView?.customBlockViews.count == 1)
        let (frames, usualFrames) = (units(host).map(\.frame), units(usual).map(\.frame))
        #expect(frames.count == 3 && frames[1].height == 80)
        #expect(frames[0] == usualFrames[0] && frames[2].size == usualFrames[2].size)
    }

    @Test("A view for HTML keeps its state while the end of the element is received")
    func aViewForHTMLKeepsItsState() async {
        struct Player: View {
            // MARK: - State Properties
            @State private var hasAppeared = false

            // MARK: - Public Properties
            let block: MarkdownCustomBlock<String>
            let didAppear: () -> Void

            // MARK: - Subviews
            var body: some View {
                Text(block.content).frame(height: 80).onAppear {
                    if !hasAppeared { didAppear() }
                    hasAppeared = true
                }
            }
        }
        var appearances = 0
        var last: MarkdownCustomBlock<String>?
        func content(_ source: String, isComplete: Bool = false) -> some View {
            MarkdownView(source, isComplete: isComplete).markdownBlockView(for: .html(element: "video")) { block in
                last = block
                return Player(block: block) { appearances += 1 }
            }
        }
        let source = "<video src=\"a.mp4\"></video>"
        let host = HostedView(content("<video src=\"a.mp4\">"))
        await host.wait { appearances == 1 }
        for length in "<video src=\"a.mp4\">".count ... source.count {
            host.content = content(String(source.prefix(length)))
            #expect(units(host).map(\.frame.height) == [80])
        }
        host.content = content(source, isComplete: true)
        await host.wait { last?.isComplete == true }
        #expect(last?.isComplete == true && last?.content == source && appearances == 1)
    }

    @Test("Finishing a message completes its last block")
    func finishingAMessageCompletesItsLastBlock() async {
        let model = Model()
        let host = HostedView(content("```a\n1", model, isComplete: false))
        await host.wait { model.blocks.last?.isComplete == false }
        #expect(model.blocks.last?.isComplete == false)
        host.content = content("```a\n1", model, isComplete: true)
        await host.wait { model.blocks.last?.isComplete == true }
        #expect(model.blocks.last?.isComplete == true)
    }

    @Test("The text decides about the direction, and the view is on the side where a line starts")
    func theTextDecidesAboutTheDirection() throws {
        let model = Model()
        let host = HostedView(content("שלום\n\n- שלום\n\n  ```a\n  1\n  ```", model))
        #expect(model.layoutDirection == .rightToLeft)
        let unit = try #require(units(host).last)
        #expect(unit.frame.maxX < 400 && unit.content?.textRects(for: NSRange(location: 0, length: 1)).first?.maxX == unit.frame
            .width)
    }

    @Test("A Markdown view inside of the view shows the usual block")
    func aNestedMarkdownViewShowsTheUsualBlock() throws {
        let host = HostedView(MarkdownView("```a\n1\n```").markdownBlockView(for: .codeBlock) { block in
            VStack {
                Text("Title")
                MarkdownView(block.source)
            }
        })
        let nested = try #require(host.textView?.customBlockViews.first)
        func texts(in view: PlatformView) -> [MarkdownTextView] {
            (view as? MarkdownTextView).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        let text = try #require(texts(in: nested).first)
        #expect(text.controller.layout.units.first?.key.identity.customBlock == nil && text.document.text == "1")
    }

    @Test("A specific type wins over a general one, and the innermost modifier over the others")
    func theMostSpecificViewWins() {
        let host = HostedView(
            MarkdownView("```a\n1\n```\n\n```b\n1\n```\n\n```c\n1\n```")
                .markdownBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(height: 10) }
                .markdownBlockView(for: .codeBlock) { _ in Color.red.frame(height: 20) }
                .markdownBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(height: 30) }
                .markdownBlockView(for: .codeBlock(language: "b")) { _ in Color.red.frame(height: 40) },
        )
        #expect(units(host).map(\.frame.height) == [10, 40, 20])
    }

    @Test("The text view is as wide as its views, which can use the whole available width", arguments: [
        (100, 100), (nil, 400),
    ] as [(CGFloat?, CGFloat)])
    func textViewIsAsWideAsItsViews(width: CGFloat?, expected: CGFloat) {
        for source in ["```a\n1\n```", "Text\n\n| a |\n|---|\n| 1 |", "| a |\n|---|\n| 1 |\n\n```a\n1\n```"] {
            // The height is the one that is assumed without a measurement, so only the width can turn out to be wrong.
            let host = HostedView(
                MarkdownView(source)
                    .markdownBlockView(for: .codeBlock) { _ in Color.red.frame(width: width, height: 200) }
                    .markdownBlockView(for: .table) { _ in Color.red.frame(width: width, height: 200) },
            )
            host.layOut()
            #expect(host.textView?.frame.width == expected)
        }
    }

    @Test("Strange sizes do not break the layout")
    func strangeSizesDoNotBreakTheLayout() {
        let host = HostedView(
            MarkdownView("```a\n1\n```\n\n```b\n1\n```\n\n```c\n1\n```\n\nEnd")
                .markdownBlockView(for: .codeBlock(language: "a")) { _ in EmptyView() }
                .markdownBlockView(for: .codeBlock(language: "b")) { _ in Color.red.frame(width: 5000, height: 20.3) }
                .markdownBlockView(for: .codeBlock(language: "c")) { _ in
                    Text("One").font(.system(size: 17))
                    Text("Two").font(.system(size: 17))
                },
        )
        let heights = units(host).map(\.frame.height)
        #expect(heights[0] == 0 && heights[1] == 21)
        // Two lines below each other
        #expect(36 ... 60 ~= heights[2])
        #expect(units(host).allSatisfy { $0.frame.width == 400 })
    }

    @Test("A view without a finite size gets no height instead of an endless layout", arguments: [CGFloat.infinity, .nan])
    func viewsWithoutAFiniteSizeGetNoHeight(length: CGFloat) {
        struct Endless: Layout {
            // MARK: - Public Properties
            let length: CGFloat

            // MARK: - Methods
            func sizeThatFits(proposal _: ProposedViewSize, subviews _: Subviews, cache _: inout ()) -> CGSize {
                CGSize(width: length, height: length)
            }

            func placeSubviews(in _: CGRect, proposal _: ProposedViewSize, subviews _: Subviews, cache _: inout ()) {}
        }
        let host = HostedView(
            MarkdownView("```a\n1\n```\n\nEnd").markdownBlockView(for: .codeBlock) { _ in Endless(length: length) { Color.red } },
        )
        #expect(units(host).first?.frame.height == 0)
    }
}

extension MarkdownTextView {
    /// The views of the app that are on screen, from top to bottom.
    var customBlockViews: [PlatformView] {
        subviews.filter(controller.customBlocks.contains).sorted { $0.frame.minY < $1.frame.minY }
    }
}

extension CustomBlockController {
    func isSelected(at index: Int) -> Bool { host(for: blocks[index]).isSelected }
}

extension EnvironmentValues {
    @Entry fileprivate var testValue = ""
}
#endif
