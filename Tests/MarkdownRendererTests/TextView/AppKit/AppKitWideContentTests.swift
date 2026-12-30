#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// Not in parallel, because AppKit knows only one gesture at a time.
@MainActor
@Suite(.serialized, .timeLimit(.minutes(1)))
struct AppKitWideContentTests {
    private final class Surroundings: NSResponder {
        // MARK: - Public Properties
        var phases: [NSEvent.Phase] = []

        // MARK: - Methods
        override func scrollWheel(with event: NSEvent) { phases.append(event.phase) }
    }

    // MARK: - Private Properties
    private static let wideLine = WideContentTests.wideLine

    private static let source = "Text\n\n```\n\(wideLine)\nshort\n```\n\nEnd"

    // MARK: - Methods
    /// Draws all layers that need it, and returns how many there were.
    private func draw(_ view: MarkdownTextView) -> Int {
        view.layers.units.values.reduce(0) { count, unit in
            let previous = unit.drawingCount
            unit.layer.displayIfNeeded()
            return count + unit.drawingCount - previous
        }
    }

    @Test("Scrolling code horizontally moves its layers and draws every part of it only once")
    func scrollingMovesTheLayers() throws {
        let stage = TestStage("Text\n\n```\n\(Self.wideLine)\nshort\n```", font: .systemFont(ofSize: 13.7))
        let controller = stage.view.controller
        let content = try #require(controller.layout.wideContent(ofUnitAt: 1))
        #expect(stage.view.layers.units.count == 2)
        var known = Set(stage.view.layers.units.keys)
        var drawings = 0
        _ = draw(stage.view)
        for offset in stride(from: 0, through: content.maximumOffset, by: 7) {
            controller.scroll(content.id, to: offset)
            stage.view.updateLayers()
            drawings += draw(stage.view)
            known.formUnion(stage.view.layers.units.keys)
        }
        #expect(known.count > 3 && drawings == known.count - 2)
        // The last characters are visible now.
        controller.scroll(content.id, to: content.maximumOffset)
        stage.view.updateLayers()
        let end = try #require(controller.layout.textRects(for: stage.range(of: "\"\nshort")).first)
        #expect(end.maxX < 320 && end.minX > 200)
        #expect(stage.image().bounds { red, _, _, _ in red < 100 }.maxX > end.maxX - 10)
    }

    // MARK: Trackpad and mouse wheel
    private func stage() -> (TestStage, Surroundings) {
        let stage = TestStage(Self.source, isScrolling: false)
        stage.view.scrollerStyle = .overlay
        let surroundings = Surroundings()
        stage.view.nextResponder = surroundings
        return (stage, surroundings)
    }

    private func offset(_ stage: TestStage) -> CGFloat { stage.view.controller.layout.units[1].contentOffset }

    private func wait(until condition: () -> Bool) async throws {
        while !condition() { try await Task.sleep(for: .milliseconds(5)) }
    }

    @Test("The mouse wheel moves code horizontally, and the surroundings vertically", .needsDisplay)
    func mouseWheel() async throws {
        let (stage, surroundings) = stage()
        let point = stage.point(at: "let")
        try stage.scroll(at: point, x: 0, y: -30)
        #expect(surroundings.phases.count == 1 && stage.view.wideContentScrollViews.isEmpty)
        while offset(stage) == 0 {
            // AppKit sometimes ignores a single event if the computer is busy.
            try stage.scroll(at: point, x: -30, y: 0)
            try await Task.sleep(for: .milliseconds(200))
        }
        #expect(surroundings.phases.count == 1)
        // There is nothing to scroll next to the code.
        try stage.scroll(at: stage.point(at: "End"), x: -30, y: 0)
        #expect(surroundings.phases.count == 2)
    }

    @Test("A gesture keeps the direction in which it starts", .needsDisplay)
    func gesturesKeepTheirDirection() async throws {
        let (stage, surroundings) = stage()
        let point = stage.point(at: "let")
        try stage.scroll(at: point, x: 0, y: 0, phase: .mayBegin)
        try stage.scroll(at: point, x: 0, y: 0, phase: .began)
        try stage.scroll(at: point, x: -1, y: -8, phase: .changed)
        try stage.scroll(at: point, x: -20, y: 0, phase: .changed)
        try stage.scroll(at: point, x: 0, y: 0, phase: .ended)
        #expect(surroundings.phases == [.began, .changed, .changed, .ended])
        #expect(offset(stage) == 0 && stage.view.wideContentScrollViews.isEmpty)

        try stage.scroll(at: point, x: 0, y: 0, phase: .mayBegin)
        try stage.scroll(at: point, x: -8, y: -1, phase: .began)
        try stage.scroll(at: point, x: 0, y: -20, phase: .changed)
        try stage.scroll(at: point, x: -20, y: 0, phase: .changed)
        try await wait { offset(stage) > 20 }
        try stage.scroll(at: point, x: 0, y: 0, phase: .ended)
        #expect(surroundings.phases.count == 4)
    }

    @Test("Code can be pulled beyond its edge, and returns on its own", .needsDisplay)
    func elasticity() async throws {
        let (stage, _) = stage()
        let point = stage.point(at: "let")
        try stage.scroll(at: point, x: 20, y: 0, phase: .began)
        for _ in 0 ..< 5 {
            try stage.scroll(at: point, x: 20, y: 0, phase: .changed)
            try await Task.sleep(for: .milliseconds(10))
        }
        try await wait { offset(stage) < 0 }
        try stage.scroll(at: point, x: 0, y: 0, phase: .ended)
        try await wait { offset(stage) == 0 }
    }

    @Test("Only the scroller itself is in the way of the mouse")
    func theMouseReachesTheText() throws {
        let (stage, _) = stage()
        stage.view.scrollerStyle = .legacy
        stage.view.updateLayers()
        let scrollView = try #require(stage.view.wideContentScrollViews.values.first)
        let content = try #require(stage.view.controller.layout.wideContent(ofUnitAt: 1))
        #expect(scrollView.frame == content.frame && stage.view.wideContentScrollViews.count == 1)
        func hit(_ point: CGPoint) -> NSView? { stage.window.contentView?.hitTest(stage.view.convert(point, to: nil)) }
        #expect(hit(stage.point(at: "let")) === stage.view)
        #expect(hit(CGPoint(x: content.frame.midX, y: content.frame.maxY - 3)) === scrollView.horizontalScroller)
        stage.view.document = MarkdownDocument(parsing: "Something else")
        stage.settle()
        #expect(stage.view.wideContentScrollViews.isEmpty && scrollView.superview == nil)
    }

    // MARK: Selection
    @Test("Dragging a selection beyond the edge scrolls code")
    func draggingBeyondTheEdge() async throws {
        let (stage, _) = stage()
        let start = stage.start(of: "let")
        try stage.send(stage.mouse(.leftMouseDown, at: start))
        try stage.send(stage.mouse(.leftMouseDragged, at: CGPoint(x: 360, y: start.y)))
        let end = try #require(stage.view.controller.layout.wideContent(ofUnitAt: 1)).maximumOffset
        // The mouse does not move anymore.
        try await wait { offset(stage) == end }
        try stage.send(stage.mouse(.leftMouseUp, at: CGPoint(x: 360, y: start.y)))
        #expect(stage.view.selectedRange == stage.range(of: Self.wideLine))
        #expect(stage.view.autoscrollTimer == nil)
    }

    @Test("The keyboard, the find command, VoiceOver and the app bring text into view that is cut off")
    func bringingTextIntoView() throws {
        let (stage, _) = stage()
        let end = stage.range(of: "\"\nshort")
        let word = NSRange(location: end.location - 5, length: 4)
        func isVisible() -> Bool {
            stage.view.controller.layout.textRects(for: word).contains { $0.width > 20 }
        }
        func reset() throws {
            let content = try #require(stage.view.controller.layout.wideContent(ofUnitAt: 1))
            stage.view.controller.scroll(content.id, to: 0)
            #expect(!isVisible())
        }
        try reset()
        FindClient(view: stage.view).scrollRangeToVisible(word)
        #expect(isVisible())
        try reset()
        stage.view.setAccessibilitySelectedTextRange(word)
        #expect(isVisible())
        try reset()
        stage.view.selectedRange = nil
        stage.view.selectedRange = word
        #expect(isVisible())
        try reset()
        try stage.click(at: stage.start(of: "let"))
        try stage.press(.right, [.command, .shift])
        #expect(isVisible())
        #expect(stage.view.selectedRange == stage.range(of: Self.wideLine))
    }

    @Test("The arrow keys return to the same column, although the code scrolls for a short line in between")
    func arrowKeysKeepTheirColumn() throws {
        let (stage, _) = stage()
        stage.view.document = MarkdownDocument(parsing: "```\n\(Self.wideLine)\nshort\n\(Self.wideLine)\n```")
        stage.settle()
        stage.view.window?.makeFirstResponder(stage.view)
        stage.view.selectedRange = NSRange(location: 0, length: 100)
        try stage.press(.right, .shift)
        try stage.press(.downArrow, .shift)
        #expect(stage.view.controller.layout.units[0].contentOffset < 50)
        #expect(stage.view.selectedRange?.length == Self.wideLine.utf16.count + 6)
        try stage.press(.downArrow, .shift)
        #expect(stage.view.selectedRange?.length == Self.wideLine.utf16.count + 7 + 101)
        #expect(stage.view.controller.layout.units[0].contentOffset > 100)
    }

    @Test("Resizing the window draws wide code only now and then")
    func resizingDrawsWideCodeOnlyNowAndThen() {
        let stage = TestStage(
            "```\n\(Self.wideLine)\n```",
            size: CGSize(width: 600, height: 200),
            isScrolling: false,
            font: .systemFont(ofSize: 13.8),
        )
        var drawings = draw(stage.view)
        for width in stride(from: 600, to: 500, by: -10) {
            stage.view.setFrameSize(CGSize(width: width, height: 200))
            stage.settle()
            drawings += draw(stage.view)
        }
        #expect(drawings <= 2)
    }
}

extension Trait where Self == ConditionTrait {
    /// AppKit moves the content of scroll views together with the display, and not at all while the display is asleep.
    fileprivate static var needsDisplay: Self {
        .enabled("The display is asleep") { CGDisplayIsAsleep(CGMainDisplayID()) == 0 }
    }
}
#endif
