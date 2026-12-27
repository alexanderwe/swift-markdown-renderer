#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Stands in for a table that is wider than the document.
final class WideTestContent: UnitContent {
    let size: CGSize
    let firstBaseline: CGFloat = 10
    let reusableWidths: ClosedRange<CGFloat> = 0 ... .infinity
    let attachments: [UnitAttachment] = []

    var drawingBounds: CGRect { CGRect(origin: .zero, size: size) }

    init(size: CGSize) {
        self.size = size
    }

    func draw(in context: CGContext, dirtyRect _: CGRect, environment _: DrawingEnvironment) {
        context.setFillColor(CGColor(red: 1, green: 0, blue: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 20, height: size.height))
        context.setFillColor(CGColor(red: 0, green: 0, blue: 1, alpha: 1))
        context.fill(CGRect(x: size.width - 20, y: 0, width: 20, height: size.height))
    }

    func textOffset(closestTo _: CGPoint) -> Int { 0 }
    func selectionRects(for _: NSRange) -> [CGRect] { [drawingBounds] }
    func textRects(for _: NSRange) -> [CGRect] { [drawingBounds] }
    func caretRect(at _: Int) -> CGRect { .zero }
    func link(at _: CGPoint) -> UnitLink? { nil }
    func links() -> [UnitLink] { [] }

    /// Returns an engine that shows all tables of a document with this content.
    func engine(for document: MarkdownDocument, style: RenderStyle = RenderStyle()) -> LayoutEngine {
        let engine = LayoutEngine.isolated()
        let arranger = DocumentArranger(
            document: document,
            width: 300,
            style: engine.cache.resolvedStyle(for: style),
            attachmentSizes: [:],
        )
        for slot in arranger.slots {
            guard case .table = slot.segment.content else { continue }
            engine.cache.insert(self, for: slot.key, textLength: 1)
        }
        return engine
    }
}

@MainActor
struct WideContentTests {
    static let wideLine = "let text = \"" + String(repeating: "wide ", count: 40) + "\""
    static let table = "| A | B |\n|---|---|\n| 1 | 2 |"
    static let rightToLeftTable = "| الاسم | القيمة |\n|---|---|\n| واحد | اثنان |"

    private func controller(_ source: String, width: CGFloat = 300) -> DocumentController {
        let controller = DocumentController(document: MarkdownDocument(parsing: source), engine: .isolated())
        finishLayout(of: controller, width: width)
        return controller
    }

    private func finishLayout(of controller: DocumentController, width: CGFloat) {
        controller.updateLayout(width: width)
        while !controller.layout.isComplete { controller.showArea(CGRect(x: 0, y: 0, width: width, height: 100_000)) }
    }

    @Test("Finds wide code with all of its chunks and its padding, and ignores code that fits")
    func findsWideCode() throws {
        let lines = (0 ..< 200).map { $0 == 150 ? Self.wideLine : "line \($0)" }
        let controller = controller("Text\n\n```\n\(lines.joined(separator: "\n"))\n```\n\n```\nshort\n```")
        let layout = controller.layout
        #expect(layout.units.count == 6)
        let contents = layout.wideContents(in: CGRect(origin: .zero, size: layout.size))
        let content = try #require(contents.first)
        #expect(contents.count == 1 && content.units == 1 ..< 5)
        // The widest line is in the third chunk, but it can be scrolled everywhere.
        #expect(layout.wideContents(in: CGRect(x: 0, y: layout.units[1].frame.minY + 1, width: 300, height: 1)) == contents)
        let background = try #require(layout.decorations.first { $0.kind == .codeBackground })
        #expect(content.frame == background.frame)
        #expect(layout.wideContent(at: CGPoint(x: 2, y: background.frame.minY + 2)) == content)
        #expect(layout.wideContent(at: CGPoint(x: 2, y: 2)) == nil)
        #expect(content.maximumOffset == (layout.units[3].content?.size.width ?? 0) - layout.units[3].frame.width)
    }

    @Test("A formula between two paragraphs scrolls on its own")
    func aFormulaScrollsOnItsOwn() throws {
        let document = MarkdownDocument(parsing: "Text\n$$x$$\nMore text")
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(
            document: document,
            width: 300,
            style: RenderStyle(),
            attachments: [.math("x", .display, fontSize: RenderStyle().bodyFont.pointSize): AttachmentMetrics(
                size: CGSize(width: 900, height: 40),
                descent: 0,
            )],
            visibleRect: CGRect(x: 0, y: 0, width: 300, height: 800),
        ))
        try #require(layout.units.count == 3)
        #expect(layout.wideContent(ofUnitAt: 0) == nil && layout.wideContent(ofUnitAt: 2) == nil)
        #expect(layout.wideContent(ofUnitAt: 1)?.units == 1 ..< 2)
    }

    @Test("Content stops at its edges, but follows a scroll view beyond them")
    func contentStopsAtItsEdges() throws {
        let controller = controller("```\n\(Self.wideLine)\n```")
        let content = try #require(controller.layout.wideContent(ofUnitAt: 0))
        var reported: [CGFloat] = []
        controller.didScrollContent = { reported.append($0.offset) }
        controller.scroll(content.id, to: 100_000)
        controller.scroll(content.id, to: -20)
        controller.scroll(content.id, to: -20, isElastic: true)
        controller.scroll(content.id, to: content.maximumOffset + 20, isElastic: true)
        #expect(reported == [content.maximumOffset, 0, -20, content.maximumOffset + 20])
    }

    @Test("The position survives streaming and other widths, but not another document")
    func thePositionSurvivesStreaming() {
        let source = "```\n\(Self.wideLine)"
        let controller = controller(source)
        controller.scroll(controller.document.segments[0].id, to: 200)
        controller.show(MarkdownDocument(parsing: source + "\nanother line\n```\n\nText"), isAnimated: true)
        finishLayout(of: controller, width: 280)
        #expect(controller.layout.units.map(\.contentOffset) == [200, 0])
        // There is enough space for a moment, for example while the device is rotated.
        finishLayout(of: controller, width: 5000)
        #expect(controller.layout.units[0].contentOffset == 0)
        finishLayout(of: controller, width: 300)
        #expect(controller.layout.units[0].contentOffset == 200)
        controller.show(MarkdownDocument(parsing: "```\nother \(Self.wideLine)\n```"), isAnimated: false)
        finishLayout(of: controller, width: 300)
        #expect(controller.layout.units[0].contentOffset == 0)
    }

    @Test("Tables start at their right edge in right-to-left documents, code always on the left")
    func theStartDependsOnTheWritingDirection() {
        let table = WideTestContent(size: CGSize(width: 800, height: 60))
        for (source, start) in [(Self.table, CGFloat(0)), (Self.rightToLeftTable, 500)] {
            let document = MarkdownDocument(parsing: source)
            let controller = DocumentController(document: document, engine: table.engine(for: document))
            finishLayout(of: controller, width: 300)
            #expect(controller.layout.units[0].contentOffset == start)
            // The distance from the start stays the same if there is less space.
            controller.scroll(controller.document.segments[0].id, to: abs(start - 100))
            finishLayout(of: controller, width: 250)
            #expect(controller.layout.units[0].contentOffset == (start == 0 ? 100 : 450))
        }

        var style = RenderStyle()
        style.layoutDirection = .rightToLeft
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("مرحبا\n\n```\n\(Self.wideLine)\n```", style: style))
        #expect(layout.wideContent(ofUnitAt: 1)?.offset == 0)
    }

    @Test("Text that is not visible is scrolled into view with as little movement as possible")
    func textIsScrolledIntoView() throws {
        let controller = controller("```\nstart \(Self.wideLine) end\n```")
        let document = controller.document.text as NSString
        let content = try #require(controller.layout.wideContent(ofUnitAt: 0))
        controller.scrollContent(toShow: document.range(of: "start"))
        #expect(controller.layout.units[0].contentOffset == 0)
        controller.scrollContent(toShow: document.range(of: "end"))
        #expect(controller.layout.units[0].contentOffset == content.maximumOffset)
        let rect = try #require(controller.layout.textRects(for: document.range(of: "end")).first)
        #expect(content.frame.contains(rect))
        // What is visible already does not move.
        controller.scroll(content.id, to: content.maximumOffset - 1)
        controller.scrollContent(toShow: NSRange(location: document.length - 6, length: 2))
        #expect(controller.layout.units[0].contentOffset == content.maximumOffset - 1)
        controller.scrollContent(toShow: NSRange(location: 0, length: 0))
        #expect(controller.layout.units[0].contentOffset == 0)
    }

    @Test("Scrolled text disappears at the edge of the background, and so does its highlight")
    func scrolledTextIsCutOffAtTheEdgeOfTheBackground() throws {
        let controller = controller("```\n\(Self.wideLine)\nab\n```")
        let range = NSRange(location: 0, length: Self.wideLine.utf16.count)
        for offset in [CGFloat(0), 40] {
            controller.scroll(controller.document.segments[0].id, to: offset)
            let layout = controller.layout
            let image = TestImage(size: layout.size) { context in
                layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: .test)
            }
            // Characters can have some space around them.
            #expect(offset == 0 ? image.inkBounds.minX > 11 : image.inkBounds.minX < 6)
            #expect(image.inkBounds.maxX > 294)
            let rect = try #require(layout.selectionRects(for: range).first)
            #expect(rect.minX == (offset == 0 ? 12 : 0) && rect.maxX == 300)
        }
        // The end of the short line is not visible anymore, but the line break behind it still is.
        let line = NSRange(location: range.length + 1, length: 2)
        #expect(controller.layout.selectionRects(for: line).isEmpty)
        #expect(controller.layout.textRects(for: line).isEmpty)
    }
}
#endif
