#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitLayoutRendererTests {
    // MARK: - Private Properties
    private let renderer = UIKitLayoutRenderer(attachments: AttachmentController())
    private let area = CGRect(x: 0, y: 0, width: 360, height: 800)

    // MARK: - Methods
    private func layout(_ source: String, width: CGFloat = 360, reusing previous: DocumentLayout = .empty) -> DocumentLayout {
        LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: width), reusing: previous)
    }

    /// Shows a layout and returns how many layers had to be drawn for it.
    private func show(_ layout: DocumentLayout, in area: CGRect? = nil, reveals: [Reveal] = []) -> Int {
        let count = renderer.drawCount
        renderer.show(layout, in: area ?? self.area, reveals: reveals)
        for layer in renderer.visibleLayers { layer.displayIfNeeded() }
        return renderer.drawCount - count
    }

    @Test("Every visible unit and marker has a layer that covers everything it draws")
    func everyVisibleUnitHasALayer() {
        let layout = layout("# Title\n\nText\n\n- Item")
        #expect(show(layout) == 4)
        let frames = renderer.visibleLayers.map(\.frame)
        for unit in layout.units {
            guard let content = unit.content else { continue }
            #expect(frames.contains { $0.contains(unit.documentRect(for: content.drawingBounds)) })
        }
        #expect(renderer.visibleLayers.allSatisfy { $0.contents != nil })
    }

    @Test("Showing the same layout again draws nothing")
    func showingTheSameLayoutAgainDrawsNothing() {
        let layout = layout(TestDocuments.everything)
        #expect(show(layout) > 10)
        #expect(show(layout) == 0)
    }

    @Test("Text that arrives only draws its own unit, and units that move are not drawn again")
    func onlyNewTextIsDrawn() {
        let first = layout("One\n\nTwo\n\nThree")
        _ = show(first)
        let second = layout("One\n\nTwo\n\nThree and four", reusing: first)
        #expect(show(second) == 1)
        // Everything below the new paragraph moves down.
        let third = LayoutEngine(cache: LayoutCache()).finishedLayout(
            LayoutRequest("One\n\nTwo\n\nThree and four\n\nEnd"),
            reusing: second,
        )
        #expect(show(third) == 1)
        #expect(renderer.visibleLayers.count == 4)
    }

    @Test("Units that move keep their pixels")
    func unitsThatMoveKeepTheirPixels() {
        let engine = LayoutEngine.isolated()
        _ = show(engine.finishedLayout(LayoutRequest("One\n\nTwo")))
        let positions = renderer.visibleLayers.map(\.position.y)
        #expect(show(engine.finishedLayout(LayoutRequest("New\n\nOne\n\nTwo"))) == 1)
        #expect(renderer.visibleLayers.map(\.position.y).max() ?? 0 > positions.max() ?? 0)
    }

    @Test("The number of layers depends on the visible area and not on the document")
    func theNumberOfLayersDependsOnTheVisibleArea() {
        let layout = layout(TestDocuments.long(paragraphs: 400))
        for y in stride(from: 0, to: layout.size.height, by: 2 * area.height) {
            let previous = Set(renderer.visibleLayers.map(ObjectIdentifier.init))
            _ = show(layout, in: area.offsetBy(dx: 0, dy: y))
            let current = Set(renderer.visibleLayers.map(ObjectIdentifier.init))
            #expect(!current.isEmpty && current.count < 60)
            // Layers are used again for other units.
            #expect(current.intersection(previous).count == min(current.count, previous.count))
        }
    }

    @Test("Another tint or appearance draws the same layers again")
    func anotherTintDrawsTheSameLayersAgain() {
        let layout = layout("Text with a [link](https://example.com)")
        #expect(show(layout) == 1)
        let layers = renderer.visibleLayers
        renderer.setEnvironment(tint: .red, traits: UITraitCollection(userInterfaceStyle: .dark))
        #expect(show(layout) == 1)
        #expect(renderer.visibleLayers == layers)
    }

    @Test("Only units with appearing text are drawn for a frame, and once more afterwards")
    func onlyAppearingUnitsAreDrawn() {
        let layout = layout("One\n\nTwo\n\nThree")
        _ = show(layout)
        let reveal = Reveal(range: 4 ..< 7, appearance: MarkdownStreamingAppearance(opacity: 0.5))
        #expect(show(layout, reveals: [reveal]) == 1)
        #expect(show(layout, reveals: [reveal]) == 1)
        #expect(show(layout) == 1)
        #expect(show(layout) == 0)
    }

    @Test("Text that was measured without a width does not get a layer of that size")
    func textMeasuredWithoutAWidthHasASmallLayer() {
        let engine = LayoutEngine.isolated()
        _ = engine.finishedLayout(LayoutRequest("Short", width: .infinity))
        _ = show(engine.finishedLayout(LayoutRequest("Short", width: 360)))
        #expect(renderer.visibleLayers.count == 1)
        #expect(renderer.visibleLayers.allSatisfy { $0.frame.width < 360 })
    }

    @Test("Wide code is cut off at the edges, and long code is split into tiles")
    func wideAndLongCode() {
        let line = String(repeating: "wide ", count: 100)
        let lines = Array(repeating: line, count: 60).joined(separator: "\n")
        let layout = layout("```\n\(lines)\n```")
        _ = show(layout, in: CGRect(origin: .zero, size: layout.size))
        #expect(renderer.visibleLayers.count > 1)
        // The columns are a bit wider than the visible part.
        #expect(renderer.visibleLayers.allSatisfy { $0.frame.width <= 384 && $0.frame.height <= UIKitLayoutRenderer.tileLength })
        #expect(renderer.visibleLayers.allSatisfy { $0.superlayer?.masksToBounds == true && $0.superlayer?.frame.width == 360 })
        _ = show(layout, in: CGRect(x: 0, y: 0, width: 360, height: 100))
        #expect(renderer.visibleLayers.count == 1)
    }
}
#endif
