#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct CodeHighlightingTests {
    private struct Style: MarkdownCodeBlockStyle {
        // MARK: - Public Properties
        var color: Color?
        var syntaxColors: MarkdownSyntaxColors?

        // MARK: - Methods
        func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
            MarkdownCodeBlockAppearance(background: .white, textColor: color, syntaxColors: syntaxColors)
        }
    }

    // MARK: - Private Properties
    private let store = SyntaxStore()
    private let cache = LayoutCache()

    // MARK: - Methods
    private func controller(
        _ source: String,
        _ highlighter: (any MarkdownSyntaxHighlighter)?,
        visibleArea: CGRect = CGRect(x: 0, y: 0, width: 400, height: 600),
    ) -> DocumentController {
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            engine: LayoutEngine(cache: cache),
            syntaxStore: store,
            syntaxHighlighter: highlighter,
        )
        controller.showArea(visibleArea)
        controller.updateLayout(width: 400, budget: .seconds(60))
        return controller
    }

    /// The tokens of all code in a layout.
    private func tokens(_ controller: DocumentController) -> [String] {
        controller.layout.units.flatMap { unit in
            (unit.codeColors?.tokens ?? []).map { $0.description(in: unit.segment.codeChunk?.code ?? "") }
        }
    }

    private func waitForColors(_ controller: DocumentController, after action: () -> Void = {}) async {
        await withCheckedContinuation { continuation in
            controller.didHighlightCode = { continuation.resume() }
            action()
        }
        controller.didHighlightCode = nil
    }

    private func wait(until condition: () -> Bool) async throws {
        while !condition() { try await Task.sleep(for: .milliseconds(1)) }
    }

    // MARK: Results
    @Test("Code is there at once and gets its colors later, without another layout")
    func colorsArriveLater() async {
        let highlighter = StubHighlighter(isBlocked: true)
        let controller = controller("Text\n\n```swift\nlet a = \"b\"\n```", highlighter)
        #expect(controller.layout.units.count == 2 && tokens(controller).isEmpty)
        let (frames, layouts) = (controller.layout.units.map(\.frame), cache.statistics.layouts)
        var changes = 0
        controller.didChangeLayout = { _ in changes += 1 }
        await waitForColors(controller) { highlighter.unblock() }
        #expect(tokens(controller) == ["keyword let", "string \"b\""])
        #expect(changes == 0 && cache.statistics.layouts == layouts && controller.layout.units.map(\.frame) == frames)
        #expect(highlighter.codes == ["let a = \"b\""])
    }

    @Test("Another view with the same code has its colors from the beginning")
    func resultsAreShared() async {
        let highlighter = StubHighlighter()
        let source = "```swift\nlet a\n```"
        await waitForColors(controller(source, highlighter))
        #expect(tokens(controller("Another text\n\n" + source, highlighter)) == ["keyword let"])
        #expect(highlighter.codes.count == 1)
        // Another highlighter can have other results.
        #expect(tokens(controller(source, StubHighlighter())).isEmpty)
        store.removeAll()
        #expect(tokens(controller(source, highlighter)).isEmpty && store.cost == 0)
    }

    @Test("Long code is highlighted as a whole, although the layout splits it")
    func highlightsLongCode() async {
        let highlighter = StubHighlighter()
        let code = (0 ..< 200).map { "let a\($0)" }.joined(separator: "\n")
        let controller = controller("```swift\n\(code)\n```", highlighter)
        await waitForColors(controller)
        #expect(highlighter.codes == [code])
        let colored = controller.layout.units.map { $0.codeColors?.tokens.count ?? 0 }
        #expect(colored.first == 64 && controller.layout.units.count == 4)

        // The other parts have their colors as soon as they come closer, without another call.
        controller.showArea(CGRect(x: 0, y: controller.layout.size.height - 600, width: 400, height: 600))
        #expect(controller.layout.units.last?.codeColors?.tokens.count == 8 && highlighter.codes.count == 1)
    }

    @Test("The highlighter is not called for code without a language, inline code and code that a view of the app shows")
    func ignoresOtherCode() async {
        let highlighter = StubHighlighter()
        let source = "`let a`\n\n```\nlet b\n```\n\n    let c\n\n```swift\nlet d\n```"
        await waitForColors(controller(source, highlighter))
        #expect(highlighter.codes == ["let d"])
    }

    @Test("Without a highlighter, all code has one color, and it can be exchanged at any time")
    func changesTheHighlighter() async {
        let controller = controller("```swift\nlet a\n```", nil)
        #expect(tokens(controller).isEmpty)
        await waitForColors(controller) { controller.syntaxHighlighter = StubHighlighter(isBlocked: true) }
        #expect(tokens(controller).isEmpty)
        controller.syntaxHighlighter = StubHighlighter()
        await waitForColors(controller)
        #expect(tokens(controller) == ["keyword let"])
        await waitForColors(controller) { controller.syntaxHighlighter = nil }
        #expect(tokens(controller).isEmpty)
    }

    // MARK: Streaming
    @Test("Code that is being received keeps its colors, and only the newest version is highlighted")
    func streams() async throws {
        let highlighter = StubHighlighter()
        let controller = controller("```swift\nlet a", highlighter)
        await waitForColors(controller)
        let blocked = StubHighlighter(isBlocked: true)
        controller.syntaxHighlighter = blocked
        try await wait { blocked.codes.count == 1 }
        await waitForColors(controller) { blocked.unblock() }
        #expect(tokens(controller) == ["keyword let"])

        func show(_ source: String) {
            controller.show(MarkdownDocument(parsing: source), isAnimated: true)
            controller.updateLayout(width: 400)
        }
        var shown: [[String]] = []
        for end in ["let a = \"b", "let a = \"b c", "let a = \"b c\"", "let a = \"b c\"\nlet d"] {
            show("```swift\n" + end)
            shown.append(tokens(controller))
        }
        #expect(shown.allSatisfy { $0.first == "keyword let" })
        try await wait { tokens(controller) == ["keyword let", "keyword let", "string \"b c\""] }
        // The work for the first version had already begun when the others arrived.
        #expect(blocked.codes == ["let a", "let a = \"b", "let a = \"b c\"\nlet d"])
        // Only the last version can be shown again.
        #expect(store.count == 2)
    }

    // MARK: Order
    /// Each block is about as high as the visible area.
    private func manyBlocks(_ count: Int) -> String {
        (0 ..< count).map { index in
            "```swift\nlet a\(index)\n" + String(repeating: "\n", count: 25) + "// \(index)\n```"
        }.joined(separator: "\n\n")
    }

    private func numbers(_ codes: [String]) -> [Int] {
        codes.compactMap { $0.firstMatch(of: /a(\d+)/).flatMap { Int($0.output.1) } }
    }

    @Test("What is visible comes first, two at the same time, and what is far away does not matter")
    func visibleCodeComesFirst() async throws {
        let highlighter = StubHighlighter(isBlocked: true)
        let other = StubHighlighter(isBlocked: true)
        // Both places are taken.
        let others = (0 ..< 2).map { controller("```swift\nlet other\($0)\n```", other) }
        try await wait { other.codes.count == 2 }
        let source = manyBlocks(20)
        let height = controller(source, nil).layout.size.height / 20
        let visible = CGRect(x: 0, y: height * 10.2, width: 400, height: height * 0.6)
        let controller = controller(source, highlighter, visibleArea: visible)
        #expect(store.runningCount == SyntaxStore.maximumRunningCount && highlighter.codes.isEmpty)
        other.unblock()
        try await wait { highlighter.codes.count == 2 }
        #expect(numbers(highlighter.codes).contains(10))
        highlighter.unblock()
        try await wait { store.runningCount == 0 }
        #expect(Set(numbers(highlighter.codes)).isSubset(of: [9, 10, 11]))
        withExtendedLifetime((others, controller)) {}
    }

    @Test("Scrolling away cancels the work")
    func scrollingAwayCancels() async throws {
        let highlighter = StubHighlighter(isBlocked: true)
        let controller = controller(manyBlocks(20), highlighter, visibleArea: CGRect(x: 0, y: 0, width: 400, height: 1000))
        try await wait { highlighter.codes.count == 2 }
        controller.showArea(CGRect(x: 0, y: controller.layout.size.height - 100, width: 400, height: 100))
        highlighter.unblock()
        try await wait { store.runningCount == 0 }
        #expect(highlighter.cancellations == 2)
        #expect(Set(numbers(highlighter.codes).dropFirst(2)).isSubset(of: [18, 19]))
        #expect(numbers(highlighter.codes).contains(19))
    }

    @Test("A view that is gone does not keep others waiting")
    func disappearingViewsCancel() async throws {
        let highlighter = StubHighlighter(isBlocked: true)
        var first: DocumentController? = controller(manyBlocks(3), highlighter)
        try await wait { highlighter.codes.count == 2 }
        first?.didHighlightCode = { Issue.record("Nobody needs these colors anymore.") }
        first = nil
        highlighter.unblock()
        let second = controller("```swift\nlet b\n```", highlighter)
        await waitForColors(second)
        #expect(tokens(second) == ["keyword let"] && highlighter.cancellations == 2)
    }

    @Test("The memory for results is limited")
    func memoryIsLimited() async {
        let store = SyntaxStore(costLimit: 100_000)
        let highlighter = StubHighlighter()
        let blocks = (0 ..< 20).map { "```swift\n// \($0)\n" + String(repeating: "let a\n", count: 300) + "```" }
        for block in blocks {
            let controller = DocumentController(syntaxStore: store, syntaxHighlighter: highlighter)
            await controller.syntax.prepare(MarkdownDocument(parsing: block))
            #expect(store.cost <= 100_000)
        }
        #expect((3 ..< 20).contains(store.count))
        store.removeAll()
        #expect(store.cost == 0 && store.isEmpty)
    }

    @Test("A prepared document has its colors when it is shown for the first time")
    func preparation() async {
        let highlighter = StubHighlighter()
        let source = manyBlocks(5)
        let preparing = DocumentController(
            document: MarkdownDocument(parsing: source),
            engine: LayoutEngine(cache: cache),
            syntaxStore: store,
            syntaxHighlighter: highlighter,
        )
        await preparing.prepareLayout(width: 400)
        #expect(numbers(highlighter.codes) == [0, 1, 2, 3, 4])
        #expect(tokens(controller(source, highlighter)).first == "keyword let")
        #expect(highlighter.codes.count == 5)
    }

    // MARK: Colors
    @Test("The colors come from the theme, unless the style has its own")
    func stylesDecideAboutColors() {
        func palette(_ style: any MarkdownCodeBlockStyle, keyword: Color? = .red) -> SyntaxPalette {
            var renderStyle = RenderStyle()
            renderStyle.codeBlockStyle = style
            renderStyle.theme.codeBlock.color = .black
            renderStyle.theme.codeBlock.syntaxColors.keyword = keyword
            return CodeBlockMetrics(language: "swift", style: renderStyle).colors.palette
        }
        let red = PlatformColor(Color.red)
        #expect(palette(.automatic).colors[.keyword] == red && palette(.plain).colors[.keyword] == red)
        #expect(palette(Style()).colors[.keyword] == red)
        #expect(palette(.automatic, keyword: nil).colors[.keyword] == nil)
        // The colors of the theme could be unreadable on the background of the style.
        #expect(palette(Style(color: .green)).isEmpty)
        var own = MarkdownSyntaxColors.plain
        own.comment = .blue
        #expect(palette(Style(color: .green, syntaxColors: own)).colors == [.comment: PlatformColor(Color.blue)])
    }

    @Test("A style with one color needs no highlighter")
    func plainStylesAreNotHighlighted() async {
        let highlighter = StubHighlighter()
        let controller = controller("```swift\nlet a\n```", highlighter)
        await waitForColors(controller)
        #expect(tokens(controller) == ["keyword let"])
        controller.style.codeBlockStyle = Style(color: .green)
        controller.updateLayout(width: 400)
        #expect(tokens(controller).isEmpty)
        controller.style.codeBlockStyle = .automatic
        controller.updateLayout(width: 400)
        #expect(tokens(controller) == ["keyword let"] && highlighter.codes.count == 1)
    }

    /// The backgrounds are the usual colors of the system for `tertiarySystemFill`, which is transparent.
    @Test("The default colors are readable", arguments: [
        (TestAppearance.light, 0.937, 4.5), (.dark, 0.165, 4.5),
    ])
    func defaultColorsAreReadable(appearance: TestAppearance, background: Double, contrast: Double) {
        func luminance(_ components: [Double]) -> Double {
            let linear = components.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
        }
        let backgroundLuminance = luminance([background, background, background])
        for kind in MarkdownSyntaxToken.Kind.allCases {
            var color: CGColor?
            appearance.perform { color = MarkdownSyntaxColors.standard[kind].map { PlatformColor($0).cgColor } }
            let components = color?.components?.map(Double.init) ?? []
            guard components.count == 4 else {
                Issue.record("\(kind) has no color.")
                continue
            }
            let values = [luminance(Array(components.prefix(3))), backgroundLuminance]
            #expect((max(values[0], values[1]) + 0.05) / (min(values[0], values[1]) + 0.05) >= contrast, "\(kind)")
        }
    }
}
#endif
