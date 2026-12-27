#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitWideContentTests {
    private static let wideLine = WideContentTests.wideLine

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
#endif
