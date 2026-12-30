#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitStreamingTests {
    /// How often every segment was drawn so far, including what is still missing for the next frame.
    private func drawingCounts(_ view: MarkdownTextView) -> [Int] {
        CATransaction.flush()
        return view.document.segments.map { view.layers.units[UnitTile.ID(unit: $0.id, row: 0, column: 0)]?.drawingCount ?? 0 }
    }

    private func marker(_ view: MarkdownTextView) -> CALayer? {
        view.layers.decorations.first { if case .marker = $0.shape?.kind { true } else { false } }?.layer
    }

    @Test("New text is redrawn for every frame until it has its final appearance")
    func newTextIsRedrawnForEveryFrame() async throws {
        let stage = TestStage("One\n\nTwo")
        let view = stage.view
        view.streamingAnimation = .fade(duration: 0.3)
        #expect(drawingCounts(view) == [1, 1] && view.animationLink == nil)

        view.setDocument(MarkdownDocument(parsing: "One\n\nTwo and\n\n- Three"), animated: true)
        stage.settle()
        // A hidden window has no frames, so the test calls the method of the display link itself.
        #expect(view.animationLink != nil)
        #expect(drawingCounts(view) == [1, 2, 1])
        view.showNextFrame()
        #expect(drawingCounts(view) == [1, 3, 2])
        #expect(try #require(marker(view)).opacity < 1)

        try await Task.sleep(for: .seconds(0.35))
        view.showNextFrame()
        let final = drawingCounts(view)
        #expect(final[1] >= 4 && final[2] >= 3)
        #expect(view.animationLink == nil)
        #expect(marker(view)?.opacity == 1)
        view.updateLayers()
        #expect(drawingCounts(view) == final)
    }

    @Test(
        "A line that grows does not blend with a stretched image of its previous width",
        arguments: [.identity, .fade] as [any MarkdownStreamingAnimation],
    )
    func growingTextIsNotStretched(animation: any MarkdownStreamingAnimation) {
        let stage = TestStage("- One\n\nTwo")
        let view = stage.view
        view.streamingAnimation = animation
        let widths = ["- One\n- Two\n\nTwo and", "1. One\n2. Two\n\nTwo and three"].map { source in
            view.setDocument(MarkdownDocument(parsing: source), animated: true)
            stage.settle()
            view.showNextFrame()
            CATransaction.flush()
            // Core Animation adds its own animations while the layers are drawn, which is later than the update.
            #expect(implicitAnimations(view.layers.root) == [])
            return view.layers.units.values.map(\.layer.bounds.width).max() ?? 0
        }
        #expect(widths[0] < widths[1])
    }

    private func implicitAnimations(_ layer: CALayer) -> [String] {
        (layer.animationKeys() ?? []) + (layer.sublayers ?? []).flatMap(implicitAnimations)
    }

    @Test("Without an animation, no display link runs")
    func withoutAnAnimationNoDisplayLinkRuns() {
        let stage = TestStage("One")
        stage.view.setDocument(MarkdownDocument(parsing: "One two"), animated: true)
        stage.settle()
        #expect(stage.view.animationLink == nil)
        stage.view.streamingAnimation = .rise
        stage.view.setDocument(MarkdownDocument(parsing: "One two three"), animated: false)
        stage.settle()
        #expect(stage.view.animationLink == nil)
    }

    @Test("The display link stops when the view leaves its window, and does not keep the view alive")
    func theDisplayLinkStopsWithoutAWindow() async throws {
        weak var view: MarkdownTextView?
        autoreleasepool {
            let stage = TestStage("One", isScrolling: false)
            view = stage.view
            stage.view.streamingAnimation = .fade(duration: 10)
            stage.view.setDocument(MarkdownDocument(parsing: "One two"), animated: true)
            stage.settle()
            #expect(stage.view.animationLink != nil)
            stage.view.removeFromSuperview()
            #expect(stage.view.animationLink == nil)
            // The animation continues if the view comes back in time.
            stage.window.contentView?.addSubview(stage.view)
            #expect(stage.view.animationLink != nil)
            stage.view.removeFromSuperview()
        }
        for _ in 0 ..< 100 where view != nil { try await Task.sleep(for: .milliseconds(20)) }
        #expect(view == nil)
    }
}
#endif
