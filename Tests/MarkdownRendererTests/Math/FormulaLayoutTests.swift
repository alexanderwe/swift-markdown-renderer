#if !os(watchOS)
import CoreGraphics
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// These tests need no SwiftMath, so they also run without the package trait `Math`.
@MainActor
struct FormulaLayoutTests {
    @Test("Views draw formulas only with the package trait")
    func standardRendererDependsOnTheTrait() {
        #if Math && (os(iOS) || os(macOS) || os(visionOS))
        #expect(StandardMathRenderer.shared is SwiftMathRenderer)
        #else
        #expect(StandardMathRenderer.shared == nil)
        #endif
        #expect((MarkdownTextView(frame: .zero).mathRenderer == nil) == (StandardMathRenderer.shared == nil))
    }

    /// The renderer makes a formula 10 points wide for every character.
    @Test("Scales down inline formulas that are wider than the line, but only as long as they are readable", arguments: [
        (length: 20, scale: 1), (length: 40, scale: 0.75), (length: 100, scale: 0.6),
    ])
    func scalesDownInlineFormulas(length: Int, scale: CGFloat) throws {
        let content = try content(of: "$\(String(repeating: "x", count: length))$", width: 300)
        let frame = try #require(content.attachments.first).frame
        #expect(abs(frame.width - 10 * CGFloat(length) * scale) < 0.01)
        #expect(abs(frame.height - 16 * scale) < 0.01)
    }

    @Test("A wide display formula keeps its size, so that it can scroll")
    func displayFormulaKeepsItsSize() throws {
        let content = try content(of: "$$\n\(String(repeating: "x", count: 100))\n$$", width: 300)
        #expect(try #require(content.attachments.first).frame.size == CGSize(width: 1000, height: 16))
        #expect(content.size.width >= 1000)
        #expect(content.drawingBounds.maxX >= 1000)
    }

    private func content(of source: String, width: CGFloat) throws -> any UnitContent {
        let controller = DocumentController(
            document: MarkdownDocument(parsing: source),
            engine: .isolated(),
            attachmentStore: AttachmentStore(),
            mathRenderer: StubMathRenderer(),
        )
        controller.updateLayout(width: width)
        return try #require(controller.layout.units.first?.content)
    }
}
#endif
