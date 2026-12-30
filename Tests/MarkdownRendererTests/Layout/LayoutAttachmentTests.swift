#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct LayoutAttachmentTests {
    // MARK: - Private Properties
    private static let source = "Before ![A cat](cat.png) after\n\nAnother paragraph"
    private static let cat = UnitAttachment.Source.image("cat.png")

    // MARK: - Methods
    @Test("Shows a description until the size of an image is known")
    func showsADescriptionUntilTheSizeOfAnImageIsKnown() throws {
        let engine = LayoutEngine.isolated()
        let first = engine.finishedLayout(LayoutRequest(Self.source))
        let placeholder = try #require(first.units[0].content?.attachments.first)
        #expect(placeholder.source == Self.cat)
        #expect(placeholder.label == "A cat")
        #expect(placeholder.offset == 7)
        #expect(placeholder.isPlaceholder)
        #expect(placeholder.frame.width > 20)

        let sizes = [Self.cat: AttachmentMetrics(size: CGSize(width: 24, height: 16))]
        let second = engine.finishedLayout(LayoutRequest(Self.source, attachments: sizes), reusing: first)
        let image = try #require(second.units[0].content?.attachments.first)
        #expect(!image.isPlaceholder)
        #expect(image.frame.size == CGSize(width: 24, height: 16))
        // Only the paragraph with the image is laid out again.
        #expect(second.units[1].content === first.units[1].content)
        #expect(engine.cache.statistics.layouts == 3)
    }

    @Test("Draws the attachment with the color of its text, or the empty box")
    func drawsTheAttachmentWithTheColorOfItsText() throws {
        let source = "[![A cat](cat.png)](https://example.com)"
        let sizes = [Self.cat: AttachmentMetrics(size: CGSize(width: 40, height: 40))]
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, attachments: sizes))
        let content = try #require(layout.units.first?.content)

        var received: [AttachmentDrawing] = []
        var environment = DrawingEnvironment(tint: .red, displayScale: 2)
        environment.drawAttachment = { drawing in
            received.append(drawing)
            drawing.context.setFillColor(drawing.textColor.cgColor)
            drawing.context.fill(drawing.frame)
            return true
        }
        let image = TestImage(size: CGSize(width: 60, height: 60)) {
            content.draw(in: $0, dirtyRect: CGRect(x: 0, y: 0, width: 60, height: 60), environment: environment)
        }
        #expect(received.map(\.attachment) == content.attachments)
        #expect(image.bounds { $3 > 200 && $0 > 200 } == CGRect(x: 0, y: 0, width: 40, height: 40))

        environment.drawAttachment = { _ in false }
        let box = TestImage(size: CGSize(width: 60, height: 60)) {
            content.draw(in: $0, dirtyRect: CGRect(x: 0, y: 0, width: 60, height: 60), environment: environment)
        }
        #expect(!box.bounds { $3 > 0 }.isNull)
        #expect(box.bounds { $3 > 200 && $0 > 200 }.isNull)
    }

    @Test("Formulas show their source while the text keeps a single character")
    func formulasShowTheirSourceWhileTheTextKeepsASingleCharacter() {
        // Built by hand, so that this test does not depend on the parser.
        let latex = #"\frac{a}{b} = \sum_{i=0}^{n} x_i + \sum_{i=0}^{n} y_i + \sum_{i=0}^{n} z_i"#
        let document = MarkdownDocument(source: "", blocks: [
            MarkdownBlock(
                id: MarkdownBlock.ID(path: [0]),
                kind: .paragraph([.text("Let "), .math("x^2"), .text(" be")]),
                sourceRange: 0 ..< 0,
            ),
            MarkdownBlock(
                id: MarkdownBlock.ID(path: [1]),
                kind: .heading(MarkdownHeading(level: 1, content: [.math("x^2")])),
                sourceRange: 0 ..< 0,
            ),
            MarkdownBlock(id: MarkdownBlock.ID(path: [2]), kind: .math(latex), sourceRange: 0 ..< 0),
        ])
        #expect(document.text == "Let \u{FFFC} be\n\u{FFFC}\n\u{FFFC}")

        var request = LayoutRequest("", width: 300)
        request.document = document
        let engine = LayoutEngine.isolated()
        let first = engine.finishedLayout(request)
        let attachments = first.units.compactMap { $0.content?.attachments.first }
        #expect(attachments.map(\.label) == ["x^2", "x^2", latex])
        #expect(attachments.map(\.source).count == Set(attachments.map(\.source)).count)
        // The long source wraps inside of its box and does not become wider than the text.
        #expect(attachments[2].frame.width <= 300)
        #expect(first.units[2].frame.height > 1.5 * first.units[0].frame.height)
        // A formula in the text is on the same baseline and hardly changes the height of the line.
        #expect(first.units[0].frame.height < 30)

        // A formula cannot wrap, so it can be wider than the document, like code.
        request.attachments = [attachments[2].source: AttachmentMetrics(size: CGSize(width: 500, height: 60), descent: 20)]
        let second = engine.finishedLayout(request, reusing: first)
        #expect(second.units[2].frame.width == 300)
        #expect(second.units[2].content?.size == CGSize(width: 500, height: 60))
        #expect(second.units[0].content === first.units[0].content)
    }

    @Test("Many formulas in a paragraph share one copy of its text")
    func manyFormulasInAParagraphShareOneCopyOfItsText() throws {
        let source = (0 ..< 900).map { "$x_{\($0)}$" }.joined(separator: " and ")
        let string = NSAttributedString(string: source)
        let storage = SharedTextStorage(sharing: string)
        let range = NSRange(location: 0, length: string.length)
        #expect(storage.attributedSubstring(from: range) === storage.attributedSubstring(from: range))
        #expect(storage.attributedSubstring(from: NSRange(location: 1, length: 3)).string == "x_{")

        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source))
        let frames = try #require(layout.units.first?.content).attachments.map(\.frame)
        #expect(frames.count == 900)
        // They follow each other from line to line, and none of them covers another one.
        #expect(zip(frames, frames.dropFirst()).allSatisfy { $1.minX >= $0.maxX || $1.minY >= $0.maxY })
    }
}
#endif
