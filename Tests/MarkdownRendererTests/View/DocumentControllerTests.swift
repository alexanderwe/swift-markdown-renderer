#if !os(watchOS)
import Foundation
import MarkdownCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct DocumentControllerTests {
    private func controller(_ source: String) -> DocumentController {
        DocumentController(document: MarkdownDocument(parsing: source), engine: .isolated())
    }

    @Test("Measuring does not change the layout, and laying out uses the measurement")
    func measuringDoesNotChangeTheLayout() {
        let cache = LayoutCache()
        let engine = LayoutEngine(cache: cache)
        let controller = DocumentController(document: MarkdownDocument(parsing: TestDocuments.everything), engine: engine)
        // Everything is in the cache, so the time on the main thread is enough also on a busy machine.
        _ = engine.finishedLayout(LayoutRequest(TestDocuments.everything, width: 300, style: controller.style))
        var changes = 0
        controller.didChangeLayout = { _ in changes += 1 }
        let size = controller.size(fitting: 300)
        #expect(changes == 0 && controller.layout.units.isEmpty)
        let statistics = cache.statistics
        controller.updateLayout(width: 300)
        #expect(changes == 1 && controller.layout.width == 300 && controller.layout.size.height == size.height)
        #expect(cache.statistics.layouts == statistics.layouts && cache.statistics.hits == statistics.hits)
        controller.updateLayout(width: 300)
        #expect(changes == 1)
    }

    @Test("Blocks do not move sideways while more text arrives", arguments: ["```\na\n```", "$$\nx\n$$", "---"])
    func blocksDoNotMoveSidewaysWhileMoreTextArrives(block: String) {
        let controller = controller(block)
        #expect(controller.size(fitting: 300).width == 300)
        controller.show(MarkdownDocument(parsing: block + "\n\nSome text"), isAnimated: false)
        #expect(controller.size(fitting: 300).width == 300)
        // This is how a container finds out how much space would be useful.
        #expect(controller.size(fitting: .infinity).width < 300)
        // A bubble around plain text is only as wide as the text.
        #expect(self.controller("Some text").size(fitting: 300).width < 200)
    }

    @Test("Long documents are completed in the background")
    func longDocumentsAreCompletedInTheBackground() async {
        let controller = controller(TestDocuments.long(paragraphs: 2000))
        controller.updateLayout(width: 300)
        #expect(!controller.layout.isComplete)
        let visible = controller.layout.unitIndices(in: CGRect(x: 0, y: 0, width: 300, height: 100))
        #expect(!controller.layout.units[visible].isEmpty)
        await confirmation { confirm in
            await withCheckedContinuation { continuation in
                controller.didChangeLayout = { _ in
                    confirm()
                    continuation.resume()
                }
            }
        }
        #expect(controller.layout.isComplete)
    }

    @Test("An estimated size for another width is not used after the whole layout is known", .timeLimit(.minutes(1)))
    func estimatedSizesAreForgotten() async throws {
        let controller = controller((0 ..< 3000).map { "Text \($0)" }.joined(separator: "\n\n"))
        controller.style = RenderStyle(font: .system(size: 17))
        controller.updateLayout(width: 300)
        // This is how a container finds out how much space would be useful.
        let estimate = controller.size(fitting: 200)
        #expect(!controller.layout.isComplete && estimate.height != controller.layout.size.height)
        while !controller.layout.isComplete { try await Task.sleep(for: .milliseconds(5)) }
        // No line is long enough for a line break.
        #expect(controller.size(fitting: 200).height == controller.layout.size.height)
    }

    @Test("A new size is only requested if the current one is wrong, and only once")
    func aNewSizeIsOnlyRequestedIfTheCurrentOneIsWrong() async {
        let controller = controller("Hello")
        controller.updateLayout(width: 300)
        let size = controller.size(fitting: 300)
        // SwiftUI rounds to pixels and usually makes the view wider than its text.
        #expect(!controller.needsNewSize(insteadOf: CGSize(width: 300, height: size.height + 0.4)))
        #expect(!controller.needsNewSize(insteadOf: .zero))
        #expect(controller.needsNewSize(insteadOf: CGSize(width: 300, height: 5)))
        #expect(!controller.needsNewSize(insteadOf: CGSize(width: 300, height: 5)))
        controller.show(MarkdownDocument(parsing: "Hello\n\nworld"), isAnimated: false)
        controller.updateLayout(width: 300)
        #expect(controller.needsNewSize(insteadOf: size))

        // The width also matters if it was an estimate.
        controller.show(MarkdownDocument(parsing: TestDocuments.long(paragraphs: 3000)), isAnimated: false)
        _ = controller.size(fitting: 5000)
        controller.updateLayout(width: 5000)
        #expect(!controller.layout.isComplete)
        while !controller.layout.isComplete {
            try? await Task.sleep(for: .milliseconds(5))
        }
        let isRequested = controller.needsNewSize(insteadOf: CGSize(width: 5000, height: controller.layout.size.height))
        #expect(isRequested == (controller.layout.size.width != 5000))
    }

    @Test("Showing another part lays it out at once and keeps the text on screen in place")
    func showingAnotherPartLaysItOutAtOnce() throws {
        let controller = controller(TestDocuments.long(paragraphs: 3000))
        controller.updateLayout(width: 300)
        let middle = CGRect(x: 0, y: controller.layout.size.height / 2, width: 300, height: 60)
        let before = controller.layout
        controller.showArea(middle)
        let unit = try #require(controller.layout.unitIndex(closestTo: middle.minY))
        #expect(controller.layout.units[unit].content != nil)

        let previousUnit = try #require(before.unitIndex(closestTo: middle.minY))
        let displacement = controller.displacement(of: middle.minY, since: before)
        #expect(controller.layout.units[previousUnit].frame.minY == before.units[previousUnit].frame.minY + displacement)
    }

    @Test("The selection stays within the text")
    func theSelectionStaysWithinTheText() {
        let controller = controller("Hello world")
        controller.selectedRange = NSRange(location: 6, length: 100)
        #expect(controller.selectedRange == NSRange(location: 6, length: 5))
        controller.show(MarkdownDocument(parsing: "Hello wo"), isAnimated: false)
        #expect(controller.selectedRange == NSRange(location: 6, length: 2))
        controller.show(MarkdownDocument(parsing: "Hello"), isAnimated: false)
        #expect(controller.selectedRange == nil)
        controller.selectedRange = NSRange(location: 2, length: 0)
        #expect(controller.selectedRange == nil)
    }

    @Test("Another document does not inherit the selection")
    func anotherDocumentDoesNotInheritTheSelection() {
        let controller = controller("Hello world")
        controller.selectedRange = NSRange(location: 6, length: 5)
        controller.show(MarkdownDocument(parsing: "Hello **world**, how are you?"), isAnimated: true)
        #expect(controller.selectedRange == NSRange(location: 6, length: 5))
        controller.show(MarkdownDocument(parsing: "A different message"), isAnimated: false)
        #expect(controller.selectedRange == nil)
    }

    @Test("Only the units with new text are animated")
    func onlyTheUnitsWithNewTextAreAnimated() {
        let controller = controller("One\n\nTwo")
        controller.streamingAnimation = .fade(duration: 1)
        controller.updateLayout(width: 300)
        #expect(controller.animatedUnits(at: 0).isEmpty)
        controller.show(MarkdownDocument(parsing: "One\n\nTwo and\n\n- Three"), isAnimated: true, at: 0)
        controller.updateLayout(width: 300)
        #expect(controller.animatedUnits(at: 0.5) == IndexSet([1, 2]))
        #expect(!controller.reveals(at: 0.5, reducesMotion: false).isEmpty)
        #expect(controller.animatedUnits(at: 1).isEmpty)
        controller.show(MarkdownDocument(parsing: "Another"), isAnimated: false, at: 2)
        controller.updateLayout(width: 300)
        #expect(controller.animatedUnits(at: 2).isEmpty)
    }

    @Test("Positions in the document survive the way to the screen and back")
    func positionsInTheDocumentSurviveTheWayToTheScreenAndBack() {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(TestDocuments.everything, width: 300))
        for unit in layout.units {
            for offset in [unit.segment.textRange.location, NSMaxRange(unit.segment.textRange)] {
                let caret = layout.caretRect(at: offset)
                guard caret.midX <= unit.frame.maxX else { continue }
                let returned = layout.caretRect(at: layout.textOffset(closestTo: CGPoint(x: caret.midX, y: caret.midY)))
                #expect(abs(returned.midX - caret.midX) < 0.6 && returned.minY == caret.minY, "\(offset)")
            }
        }
    }

    @Test("Selections cover several blocks and stay inside of their frames")
    func selectionsCoverSeveralBlocks() throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("One\n\n```\na\n\nb\n```\n\nTwo", width: 300))
        // "One", "a", an empty line, "b" and "Two".
        let rects = layout.selectionRects(for: NSRange(location: 0, length: 11))
        #expect(rects.count == 5)
        #expect(rects.dropLast().allSatisfy { rect in layout.units.contains { $0.frame.maxX == rect.maxX } })
        let last = try #require(rects.last)
        #expect(last.width < 60)
        #expect(layout.selectionRects(for: NSRange(location: 3, length: 0)).isEmpty)
    }

    @Test("Scrolled code moves the text, its positions and all of its chunks")
    func scrolledCodeMovesTheTextAndItsPositions() throws {
        let lines = (0 ..< 100).map { $0 == 3 ? String(repeating: "wide ", count: 40) : "line \($0)" }
        let controller = controller("```\n\(lines.joined(separator: "\n"))\n```")
        controller.updateLayout(width: 300)
        while !controller.layout.isComplete { controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 5000)) }
        #expect(controller.layout.units.count == 2)
        let block = try #require(controller.layout.units.first?.id)
        let caret = controller.layout.caretRect(at: 0)
        controller.scroll(block, to: 50)
        #expect(controller.layout.units.map(\.contentOffset) == [50, 50])
        #expect(controller.layout.caretRect(at: 0).minX == caret.minX - 50)
        controller.scroll(block, to: 100_000)
        #expect(Set(controller.layout.units.map(\.contentOffset)).count == 1)
        controller.updateLayout(width: 280)
        #expect(controller.layout.units[0].contentOffset > 50)
    }

    @Test("Links have a range in the document")
    func linksHaveARangeInTheDocument() throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("Text\n\nGo [here](https://example.com)"))
        let rect = try #require(layout.textRects(for: NSRange(location: 8, length: 4)).first)
        let link = try #require(layout.link(at: CGPoint(x: rect.midX, y: rect.midY)))
        #expect(link.range == NSRange(location: 8, length: 4) && link.url == URL(string: "https://example.com"))
        #expect(layout.link(at: CGPoint(x: rect.minX - 5, y: rect.midY)) == nil)
    }

    @Test("Accessibility describes images, formulas and markers")
    func accessibilityDescribesImagesFormulasAndMarkers() {
        let document = MarkdownDocument(parsing: "# Title\n\n1. ![A cat](a.png) and $x$\n\n> Quote\n\n```swift\ncode\n```\n\n---")
        let items = document.segments.map(\.accessibilityItem)
        #expect(items.map(\.role) == [.heading(level: 1), .text, .text, .code(language: "swift"), .separator])
        #expect(items.map(\.label) == ["Title", "A cat and x", "Quote", "code", ""])
        #expect(items.map(\.marker) == [nil, .number(1), nil, nil, nil])
        #expect(items.map(\.isQuoted) == [false, false, true, false, false])
    }

    @Test("The platform view draws the document")
    func thePlatformViewDrawsTheDocument() {
        let view = MarkdownTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
        view.document = MarkdownDocument(parsing: "Hello **world**")
        view.theme.text.color = .red
        view.lineSpacing = 4
        #expect(view.controller.size(fitting: 300).height > 0)
        #expect(view.controller.style.lineSpacing == 4 && view.theme.text.color == .red)
    }
}
#endif
