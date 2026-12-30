#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Views of the app in an AppKit text view.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct AppKitCustomBlockTests {
    @Observable
    final class Model {
        var height: CGFloat = 100
    }

    private struct ResizableDiagram: View {
        // MARK: - Public Properties
        let model: Model
        let isFirst: Bool

        // MARK: - Subviews
        var body: some View {
            Color.red.frame(width: 100, height: isFirst ? model.height : 100)
        }
    }

    // MARK: - Private Properties
    /// Text of two lines and diagrams of 100 points in turn.
    private static let diagrams = (0 ..< 100)
        .map { "Text \($0) with more words than there is space for in one line\n\n```a\ndiagram \($0)\n```" }
        .joined(separator: "\n\n")

    // MARK: - Methods
    private func stage(_ source: String, height: CGFloat = 100) -> TestStage {
        let stage = TestStage(source, font: .systemFont(ofSize: 17))
        stage.view.setBlockView(for: .codeBlock(language: "a")) { _ in Color.red.frame(width: 100, height: height) }
        stage.settle()
        return stage
    }

    @Test("Shows views only near the visible area, and the text on screen does not jump")
    func showsViewsOnlyNearTheVisibleArea() async throws {
        let stage = stage(Self.diagrams)
        try await stage.settleCompletely()
        #expect(!stage.view.customBlockViews.isEmpty && stage.view.customBlockViews.count < 12)
        var frames: [CGFloat] = []
        for step in 1 ... 40 {
            stage.scroll(to: CGFloat(step) * 90)
            stage.settle()
            #expect(stage.view.customBlockViews.count < 12)
            let visible = stage.view.visibleRect
            // Every view on screen has its place in the layout.
            for unit in stage.view.controller.layout.units
                where unit.key.identity.customBlock != nil && unit.frame.intersects(visible)
            {
                #expect(stage.view.customBlockViews.contains { $0.frame == unit.frame })
                #expect(unit.frame.height == 100)
            }
            frames.append(visible.minY)
        }
        #expect(frames == frames.sorted())
    }

    @Test("Text on screen stays where it is when a view above changes its size")
    func textStaysWhenAViewAboveChanges() async throws {
        let model = Model()
        let stage = TestStage(Self.diagrams, font: .systemFont(ofSize: 17))
        stage.view.setBlockView(for: .codeBlock(language: "a")) { block in
            ResizableDiagram(model: model, isFirst: block.content.code == "diagram 0")
        }
        try await stage.settleCompletely()
        stage.scroll(to: 170)
        stage.settle()
        func position() -> CGFloat { stage.view.convert(stage.point(at: "Text 2"), to: nil).y }
        let before = position()
        let height = stage.view.frame.height
        model.height = 180
        // The rest can be laid out again in the background.
        for _ in 0 ..< 500 where stage.view.frame.height != height + 80 {
            try await Task.sleep(for: .milliseconds(5))
            stage.settle()
        }
        #expect(stage.view.frame.height == height + 80)
        #expect(position() == before)
    }

    // MARK: Selection
    @Test("Dragging over a view selects all of it, and copying gives the source text")
    func draggingSelectsTheWholeView() throws {
        let stage = stage("Before\n\n```a\none\ntwo\n```\n\nAfter")
        let frame = try #require(stage.view.customBlockViews.first?.frame)
        try stage.drag(from: stage.start(of: "Before"), to: [CGPoint(x: 20, y: frame.minY + 10)])
        #expect(stage.view.selectedRange == NSRange(location: 0, length: 7))
        try stage.drag(from: stage.start(of: "Before"), to: [CGPoint(x: 20, y: frame.maxY - 10)])
        let range = try #require(stage.view.selectedRange)
        #expect(range == NSRange(location: 0, length: 14))
        #expect(stage.view.document.plainText(in: range).contains("one\ntwo"))
        #expect(stage.view.controller.customBlocks.isSelected(at: 0))
        try stage.click(at: stage.point(at: "After"))
        #expect(!stage.view.controller.customBlocks.isSelected(at: 0))
    }

    @Test("The keyboard moves over a view in one step", arguments: [TestKey.right, .downArrow])
    func theKeyboardMovesOverAView(key: TestKey) throws {
        let stage = stage("Before\n\n```a\none\ntwo\nthree\n```\n\nAfter")
        stage.window.makeFirstResponder(stage.view)
        stage.view.selectedRange = NSRange(location: 0, length: 7)
        var lengths: [Int] = []
        for _ in 0 ..< 3 {
            try stage.press(key, .shift)
            lengths.append(stage.view.selectedRange?.length ?? 0)
        }
        // "Before⏎one⏎two⏎three⏎After"
        #expect(lengths.allSatisfy { $0 <= 7 || $0 >= 20 } && lengths.last.map { $0 > 20 } == true)
        let back: TestKey = key.code == TestKey.right.code ? .left : .upArrow
        for _ in 0 ..< 3 {
            try stage.press(back, .shift)
            let length = stage.view.selectedRange?.length ?? 0
            #expect(length <= 7 || length >= 20)
        }
        #expect((stage.view.selectedRange?.length ?? 0) <= 7)
    }

    // MARK: Accessibility
    @Test("The view is read at its place between the text")
    func theViewIsReadAtItsPlace() throws {
        let code = (0 ..< 500).map { "line \($0)" }.joined(separator: "\n")
        let stage = stage("Before\n\n- ```a\n  one\n  ```\n\nBetween\n\n```a\n\(code)\n```\n\nAfter")
        let children = try #require(stage.view.accessibilityChildren())
        #expect(children.count == 5)
        let blocks = children.compactMap { $0 as? CustomBlockElement }
        #expect(blocks.count == 2 && children[1] as? CustomBlockElement === blocks[0])
        #expect(blocks[0].accessibilityLabel() == "•" && blocks[1].accessibilityLabel() == nil)
        let content = blocks.map { $0.accessibilityChildren()?.first as? NSView }
        #expect(content == stage.view.customBlockViews && content.count == 2)
        #expect(content[0]?.accessibilityParent() as? CustomBlockElement === blocks[0])
        #expect(blocks.allSatisfy { $0.accessibilityFrame().height == 100 })
    }

    @Test("A view that is far away is created when an assistive technology asks for it")
    func aViewFarAwayCanBeReached() async throws {
        let stage = stage(Self.diagrams)
        try await stage.settleCompletely()
        let last = try #require(stage.view.accessibilityChildren()?.last as? CustomBlockElement)
        let content = try #require(last.accessibilityChildren()?.first as? NSView)
        #expect(content.superview === stage.view && content.frame.minY > 5000)
        // It disappears again with the next step of the scroll view.
        stage.scroll(to: 10)
        #expect(content.superview == nil)
    }

    // MARK: Changes
    @Test("Without its view, a block is text again")
    func aBlockCanBecomeTextAgain() {
        let stage = stage("```a\none\n```\n\n```b\none\n```")
        #expect(stage.view.customBlockViews.count == 1)
        let height = stage.view.frame.height
        stage.view.removeBlockView(for: .codeBlock(language: "a"))
        stage.settle()
        #expect(stage.view.customBlockViews.isEmpty && stage.view.frame.height < height)
        #expect(stage.view.subviews.allSatisfy { $0 is CopyButton })
    }

    @Test("Printing contains the views on all pages")
    func printingContainsTheViews() async throws {
        let stage = stage(Self.diagrams)
        try await stage.settleCompletely()
        var range = NSRange()
        _ = stage.view.knowsPageRange(&range)
        #expect(stage.view.customBlockViews.count == 100)
        stage.scroll(to: 10)
        #expect(stage.view.customBlockViews.count < 12)
    }
}
#endif
