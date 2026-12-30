#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct RevealDrawingTests {
    @Test("Drawing in parts leaves no seams", arguments: TestDocuments.all)
    func drawingInPartsLeavesNoSeams(source: String) {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 240))
        let whole = image(of: layout)
        for length in [1, 7, 40] {
            let end = layout.units.last.map { NSMaxRange($0.segment.textRange) } ?? 0
            let reveals = stride(from: 0, to: end, by: length).map {
                Reveal(range: $0 ..< min($0 + length, end), appearance: .identity)
            }
            let parts = image(of: layout, reveals: reveals)
            let difference = zip(whole.pixels, parts.pixels).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }
            // Glyphs of connected scripts overlap at the edges, which changes the smoothing of single pixels.
            #expect(difference <= 8, "\(length)")
        }
    }

    @Test("New text fades while the text before it stays", arguments: [
        ("Some words that are already there and new ones", 34),
        ("كلمات عربية موجودة وكلمات جديدة", 19),
        ("Some *slanted words* and *new* ones", 14),
    ])
    func newTextFadesWhileTheTextBeforeItStays(source: String, start: Int) throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 170))
        let content = try #require(layout.units.first?.content)
        let end = MarkdownDocument(parsing: source).text.utf16.count
        let hidden = image(
            of: layout,
            reveals: [Reveal(range: start ..< end, appearance: MarkdownStreamingAppearance(opacity: 0))],
        )
        let half = image(
            of: layout,
            reveals: [Reveal(range: start ..< end, appearance: MarkdownStreamingAppearance(opacity: 0.5))],
        )
        let whole = image(of: layout)

        // Neither the end of a slanted letter nor an accent of the new text is visible.
        let old = content.textRects(for: NSRange(location: 0, length: start))
        let new = content.textRects(for: NSRange(location: start, length: end - start))
        for rect in new {
            #expect(hidden.ink(in: rect.insetBy(dx: 1.5, dy: 2)) == 0)
            #expect(abs(half.ink(in: rect) / whole.ink(in: rect) - 0.5) < 0.1)
        }
        for rect in old {
            #expect(hidden.ink(in: rect.insetBy(dx: 1, dy: 2)) == whole.ink(in: rect.insetBy(dx: 1, dy: 2)))
        }
    }

    @Test("Moving and scaling keep the layout")
    func movingAndScalingKeepTheLayout() {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("Word"))
        let whole = image(of: layout).inkBounds
        let moved = image(
            of: layout,
            reveals: [Reveal(range: 0 ..< 4, appearance: MarkdownStreamingAppearance(offset: CGSize(width: 0, height: 3)))],
        )
        #expect(moved.inkBounds == whole.offsetBy(dx: 0, dy: 3))
        let scaled = image(of: layout, reveals: [Reveal(range: 0 ..< 4, appearance: MarkdownStreamingAppearance(scale: 0.5))])
            .inkBounds
        #expect(abs(scaled.width - whole.width / 2) <= 1 && abs(scaled.midX - whole.midX) <= 1)
    }

    @Test("Decorations and backgrounds fade with their text", arguments: [
        "- Item", "1. Item", "- [x] Item", "> Quote", "---", "```\ncode\n```", "`code`", "![Image](a.png)", "$x$",
    ])
    func decorationsAndBackgroundsFadeWithTheirText(source: String) {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source))
        #expect(image(of: layout).pixels.contains { $0 > 0 })
        var timeline = RevealTimeline(showing: MarkdownDocument(parsing: ""), animation: .fade)
        timeline.update(to: MarkdownDocument(parsing: source), at: 0)
        let hidden = image(of: layout, reveals: timeline.reveals(at: 0, lineHeight: 20, reducesMotion: false))
        #expect(hidden.pixels.allSatisfy { $0 == 0 })
    }

    @Test("The background of inline code moves with the text")
    func theBackgroundOfInlineCodeMovesWithTheText() {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("Text\n\n`code`"))
        let whole = image(of: layout).bounds { $3 > 0 }
        let appearance = MarkdownStreamingAppearance(offset: CGSize(width: 0, height: 3))
        #expect(image(of: layout, reveals: [Reveal(range: 0 ..< 9, appearance: appearance)]).bounds { $3 > 0 }
            == whole.offsetBy(dx: 0, dy: 3))
    }

    @Test("Shared contents do not remember an animation")
    func sharedContentsDoNotRememberAnAnimation() {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("Some `code` and a [link](https://example.com)"))
        let before = image(of: layout)
        _ = image(
            of: layout,
            reveals: [Reveal(range: 3 ..< 20, appearance: MarkdownStreamingAppearance(opacity: 0.3, scale: 0.5))],
        )
        #expect(image(of: layout).pixels == before.pixels)
    }

    // MARK: Helpers
    private func image(of layout: DocumentLayout, reveals: [Reveal] = []) -> TestImage {
        let size = CGSize(width: layout.width, height: layout.size.height + 4)
        return TestImage(size: size) { context in
            var environment = DrawingEnvironment.test
            environment.reveals = reveals
            layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: size), environment: environment)
        }
    }
}

extension TestImage {
    /// The sum of all opacities in an area.
    fileprivate func ink(in rect: CGRect) -> Double {
        let columns = max(0, Int(rect.minX * scale)) ..< min(width, max(0, Int(rect.maxX * scale)))
        let rows = max(0, Int(rect.minY * scale)) ..< min(height, max(0, Int(rect.maxY * scale)))
        return rows.reduce(0) { sum, y in
            columns.reduce(sum) { $0 + Double(pixels[(y * width + $1) * 4 + 3]) }
        }
    }
}
#endif
