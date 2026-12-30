#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct AppKitAttachmentTests {
    @Test("Shows an image as soon as it was loaded, and moves the text below it")
    func showsAnImageAsSoonAsItWasLoaded() async throws {
        let stage = TestStage("![A cat](cat.png)\n\nText")
        let height = stage.view.frame.height
        stage.view.imageLoader = StubImageLoader(size: CGSize(width: 100, height: 200))
        stage.settle()
        #expect(redArea(in: stage).isNull)
        while stage.view.controller.layout.units[0].content?.attachments.first?.isPlaceholder != false {
            try await Task.sleep(for: .milliseconds(1))
            stage.settle()
        }
        #expect(redArea(in: stage).size == CGSize(width: 100, height: 100))
        #expect(stage.view.frame.height > height + 150)
    }

    @Test("Draws a unit again if only the pixels were missing, and fades the image in")
    func drawsAUnitAgainIfOnlyThePixelsWereMissing() async throws {
        let loader = StubImageLoader()
        let store = AttachmentStore(costLimit: 0)
        let stage = TestStage("![A cat](cat.png)")
        let controller = AttachmentController(store: store)
        controller.imageLoader = loader
        controller.accessibilityPreferences.reducesMotion = false
        controller.fadeDuration = .seconds(60)
        let layers = DocumentLayers(attachments: controller)
        var animations: [String]?
        controller.didLoad = { sources in
            layers.redraw(sources)
            animations = layers.units.values.first?.layer.animationKeys()
        }
        let sizes = [UnitAttachment.Source.image("cat.png"): AttachmentMetrics(size: CGSize(width: 40, height: 20))]
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("![A cat](cat.png)", attachments: sizes))
        layers.show(
            layout,
            in: CGRect(x: 0, y: 0, width: 300, height: 100),
            environment: stage.view.layerEnvironment,
            reveals: [],
        )
        let unit = try #require(layers.units.values.first)
        unit.layer.displayIfNeeded()
        #expect(unit.drawingCount == 1 && loader.requests.count <= 1)
        #expect(unit.layer.animationKeys() == nil)
        while !unit.layer.needsDisplay() {
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(loader.requests.count == 1)
        #expect(animations == ["fadeIn"])
    }

    @Test("Shows the frames of an image that moves, without fading each of them in")
    func showsTheFramesOfAnImageThatMoves() async throws {
        let stage = TestStage("![A cat](data:image/gif;base64,\(TestFile.animation().base64EncodedString()))\n\nText")
        let attachments = stage.view.controller.attachments
        attachments.accessibilityPreferences = AccessibilityPreferences()
        stage.view.imageLoader = MarkdownRemoteImageLoader()
        stage.settle()
        while stage.view.controller.layout.units[0].content?.attachments.first?.isPlaceholder != false {
            try await Task.sleep(for: .milliseconds(1))
            stage.settle()
        }
        let source = try #require(stage.view.controller.layout.units[0].content?.attachments.first?.source)
        let unit = try #require(stage.view.layers.units.values.first { $0.contains([source]) })
        unit.layer.removeAllAnimations()
        let count = unit.drawingCount
        while unit.drawingCount < count + 5 {
            // The window is not on screen, so nothing asks the layer for its pixels.
            unit.layer.displayIfNeeded()
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(unit.layer.animationKeys() == nil)

        // Nobody sees a covered window, but its layers would still be drawn.
        stage.window.isUncovered = false
        try await Task.sleep(for: .milliseconds(200))
        unit.layer.displayIfNeeded()
        try await Task.sleep(for: .milliseconds(200))
        #expect(!unit.layer.needsDisplay())
        stage.window.isUncovered = true
        while !unit.layer.needsDisplay() { try await Task.sleep(for: .milliseconds(1)) }
    }

    private func redArea(in stage: TestStage) -> CGRect {
        stage.image().bounds { red, green, _, alpha in alpha > 200 && red > 200 && green < 50 }
    }
}
#endif
