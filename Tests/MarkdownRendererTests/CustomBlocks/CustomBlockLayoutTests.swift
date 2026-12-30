#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The space for the views of an app in a layout.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct CustomBlockLayoutTests {
    private final class Log {
        var created: [String] = []
    }

    // MARK: - Private Properties
    private static let longCode = (0 ..< 500).map { "line \($0)" }.joined(separator: "\n")

    // MARK: - Methods
    private func request(_ source: String, kinds: Set<CustomBlockKind>, size: CGSize?) -> LayoutRequest {
        let document = MarkdownDocument(parsing: source)
        let blocks = document.customBlocks(of: kinds)
        var request = LayoutRequest(source, width: 300, style: RenderStyle(font: .system(size: 17)))
        request.customBlocks = CustomBlockSizes(blocks)
        if let size { blocks.forEach { request.customBlocks.set(size, width: 300, for: $0.id) } }
        return request
    }

    @Test("A long block takes exactly the space of its view, without the background of code")
    func aBlockTakesTheSpaceOfItsView() throws {
        let source = "Before\n\n```a\n\(Self.longCode)\n```\n\nAfter"
        let engine = LayoutEngine.isolated()
        let layout = engine.finishedLayout(request(
            source,
            kinds: [.codeBlock(language: "a")],
            size: CGSize(width: 120, height: 80),
        ))
        let units = layout.units
        #expect(units.count > 3 && layout.decorations.isEmpty)
        #expect(units[1].frame.height == 80 && units[1].frame.width == 300)
        #expect(units.dropFirst(2).dropLast().allSatisfy { $0.isHidden && $0.frame.height == 0 })
        let last = try #require(units.last)
        let spacing = units[1].frame.minY - units[0].frame.maxY
        #expect(last.frame.minY == units[1].frame.maxY + spacing)
        // The same document without a view still has its own layout.
        let plain = engine.finishedLayout(request(source, kinds: [], size: nil))
        #expect(plain.size.height > 5000 && !plain.decorations.isEmpty)
    }

    @Test("Every width has a size of its own, and other widths and longer versions are estimates")
    func sizesAreEstimatedFromOtherOnes() throws {
        let document = MarkdownDocument(parsing: "```\na\n```\n\n```\nb\n```")
        let blocks = document.customBlocks(of: [.codeBlock(language: nil)])
        let id = try #require(blocks.first?.id)
        var sizes = CustomBlockSizes(blocks)
        let unknown = try #require(sizes.entry(for: document.segments[0])).metrics(width: 350)
        #expect(sizes.containsEstimates && unknown.size.height > 0 && unknown.size.width == 350)
        sizes.set(CGSize(width: 200, height: 50), width: 200, for: id)
        // Until now, the view was always as wide as possible.
        let wider = try #require(sizes.entry(for: document.segments[0])).metrics(width: 250)
        #expect(wider.size.width == 250)
        sizes.set(CGSize(width: 260, height: 30), width: 300, for: id)
        sizes = CustomBlockSizes(blocks, previous: sizes)
        let entry = try #require(sizes.entry(for: document.segments[0]))
        #expect(entry.metrics(width: 200).size.height == 50 && entry.metrics(width: 300).size.height == 30)
        #expect(entry.metrics(width: 100).size == CGSize(width: 100, height: 30))
        #expect(entry.metrics(width: 400).size == CGSize(width: 260, height: 30))
        // Other blocks of the same kind probably look like the first one.
        let other = try #require(sizes.entry(for: document.segments[1]))
        #expect(other.metrics(width: 300).size == CGSize(width: 300, height: 50))
    }

    @Test("A view is selected as a whole, with everything that was replaced")
    func aViewIsSelectedAsAWhole() {
        let source = "Before\n\n```a\n\(Self.longCode)\n```\n\nAfter"
        let request = request(source, kinds: [.codeBlock(language: "a")], size: CGSize(width: 120, height: 80))
        let layout = LayoutEngine.isolated().finishedLayout(request)
        let frame = layout.units[1].frame
        let code = (request.document.text as NSString).range(of: Self.longCode)
        #expect(layout.textOffset(closestTo: CGPoint(x: 50, y: frame.minY + 10)) == code.location)
        #expect(layout.textOffset(closestTo: CGPoint(x: 50, y: frame.maxY - 10)) == NSMaxRange(code))
        #expect(layout.selectionRects(for: code) == [CGRect(x: 0, y: frame.minY, width: 120, height: 80)])
        #expect(layout.caretRect(at: code.location).height == 80)
    }

    @Test("In a list or a quote, the view has the same place as the text that it replaces")
    func theViewHasThePlaceOfTheText() {
        let source = "- One\n\n  ```a\n  1\n  ```\n\n> ```a\n> 1\n> ```"
        let custom = LayoutEngine.isolated()
            .finishedLayout(request(source, kinds: [.codeBlock(language: nil)], size: CGSize(width: 100, height: 40)))
        let list = custom.units[1].frame
        let quote = custom.units[2].frame
        #expect(list.minX == custom.units[0].frame.minX && list.minX > 0 && quote.minX > 0)
        #expect(list.maxX == 300 && quote.maxX == 300)
    }

    // MARK: Controller
    /// Diagrams of 100 points with a paragraph above each of them.
    private func diagrams(_ count: Int) -> String {
        (0 ..< count).map { "Text \($0)\n\n```a\n\($0)\n```" }.joined(separator: "\n\n")
    }

    private func controller(_ source: String, _ log: Log) -> DocumentController {
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            style: RenderStyle(font: .system(size: 17)),
            engine: .isolated(),
        )
        var views = CustomBlockViews()
        views.set(.codeBlock(language: "a")) { block in
            log.created.append(block.content.code)
            return Color.red.frame(width: 100, height: 100)
        }
        controller.use(views)
        return controller
    }

    @Test("Only the views near the visible area are created, and the text on screen does not move for the others")
    func onlyNearbyViewsAreCreated() async {
        let log = Log()
        let controller = controller(diagrams(200), log)
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 400))
        controller.updateLayout(width: 300)
        #expect(log.created.count >= 3 && log.created.count < 10)
        #expect(Set(log.created).count == log.created.count)
        while !controller.layout.isComplete { try? await Task.sleep(for: .milliseconds(5)) }
        #expect(log.created.count < 10)

        // The views have real sizes in the layout as soon as they can be seen.
        controller.showArea(CGRect(x: 0, y: 5000, width: 300, height: 400))
        let visible = controller.layout.units[controller.layout.unitIndices(in: controller.visibleArea)]
        let blocks = visible.filter { $0.key.identity.customBlock != nil }
        #expect(!blocks.isEmpty && blocks.allSatisfy { $0.frame.height == 100 })
        #expect(log.created.count < 20)
    }

    @Test("While a message is received, a view is only created again if its block has changed")
    func viewsAreOnlyCreatedForChanges() {
        let log = Log()
        let controller = controller("```a\n1\n```", log)
        controller.updateLayout(width: 300)
        for source in ["```a\n1\n```\n\nT", "```a\n1\n```\n\nText", "```a\n1\n```\n\nText\n\n```a\n2"] {
            controller.show(MarkdownDocument(parsing: source), isAnimated: false)
            controller.updateLayout(width: 300)
        }
        #expect(log.created.filter { $0 == "1" }.count == 1 + 3)
        #expect(log.created.filter { $0 == "2" }.count == 1)
    }

    @Test("A bubble is only as wide as the view in it, other than for code")
    func aBubbleIsAsWideAsItsView() {
        for code in ["1", Self.longCode] {
            let controller = controller("```a\n\(code)\n```", Log())
            #expect(controller.size(fitting: 300) == CGSize(width: 100, height: 100))
        }
        let controller = controller("```a\n1\n```", Log())
        controller.use(CustomBlockViews())
        #expect(controller.size(fitting: 300).width == 300)
    }

    @Test("A bubble with an estimated width gets the real one, even if the height was right")
    func anEstimatedWidthIsCorrected() {
        let controller = controller("One\n\nTwo\n\n```a\n1\n```", Log())
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 1))
        #expect(controller.size(fitting: 300).width == 300)
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 400))
        controller.updateLayout(width: 300)
        let size = controller.layout.size
        #expect(size.width == 100 && controller.needsNewSize(insteadOf: CGSize(width: 300, height: size.height)))
    }

    @Test("Nothing is created without any space")
    func nothingIsCreatedWithoutSpace() {
        let log = Log()
        let controller = controller("```a\n1\n```", log)
        controller.updateLayout(width: 0)
        #expect(log.created.isEmpty)
        controller.updateLayout(width: 300)
        #expect(log.created == ["1"])
    }

    @Test("A selection never ends inside of a view")
    func aSelectionNeverEndsInAView() {
        let controller = controller("One\n\n```a\ncode\n```\n\nTwo", Log())
        // "One⏎code⏎Two"
        func select(_ location: Int, _ length: Int) -> NSRange? {
            controller.selectedRange = NSRange(location: location, length: length)
            return controller.selectedRange
        }
        controller.selectedRange = nil
        #expect(select(0, 5) == NSRange(location: 0, length: 8))
        // One step back leaves the view, and one step forward selects it again.
        #expect(select(0, 7) == NSRange(location: 0, length: 4))
        #expect(select(0, 5) == NSRange(location: 0, length: 8))
        controller.selectedRange = nil
        #expect(select(6, 6) == NSRange(location: 4, length: 8))
        #expect(select(5, 7) == NSRange(location: 8, length: 4))
        #expect(select(7, 5) == NSRange(location: 4, length: 8))
        #expect(select(5, 1) == NSRange(location: 4, length: 4))
        // Without the view, every character can be selected.
        controller.use(CustomBlockViews())
        #expect(select(5, 1) == NSRange(location: 5, length: 1))
    }
}
#endif
