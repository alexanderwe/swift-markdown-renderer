#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct UIKitAttachmentTests {
    @Test("Shows an image as soon as it was loaded, and moves the text below it")
    func showsAnImageAsSoonAsItWasLoaded() async {
        let host = HostedTextView("![A cat](cat.png)\n\nText")
        let height = host.textView.frame.height
        host.textView.imageLoader = StubImageLoader(size: CGSize(width: 100, height: 200))
        host.window.layoutIfNeeded()
        #expect(redArea(in: host).isNull)
        await host.wait { host.textView.frame.height > height + 150 }
        #expect(redArea(in: host).size == CGSize(width: 100, height: 100))
    }

    @Test("Draws a unit again if only its pixels have changed")
    func drawsAUnitAgainIfOnlyItsPixelsHaveChanged() {
        let renderer = UIKitLayoutRenderer(attachments: AttachmentController())
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("![A cat](cat.png)\n\nText"))
        renderer.show(layout, in: CGRect(x: 0, y: 0, width: 300, height: 300), reveals: [])
        renderer.visibleLayers.forEach { $0.displayIfNeeded() }
        renderer.redraw([.image("cat.png")])
        #expect(renderer.visibleLayers.filter { $0.needsDisplay() }.count == 1)
    }

    @Test("Shows the frames of an image that moves, without fading each of them in")
    func showsTheFramesOfAnImageThatMoves() async {
        let host = HostedTextView("![A cat](data:image/gif;base64,\(TestFile.animation().base64EncodedString()))\n\nText")
        let attachments = host.textView.controller.attachments
        attachments.playsAnimations = { true }
        attachments.reducesMotion = { false }
        host.textView.imageLoader = MarkdownRemoteImageLoader()
        host.window.layoutIfNeeded()
        let layers = { host.textView.renderer.visibleLayers }
        await host.wait { host.textView.controller.layout.units[0].content?.attachments.first?.isPlaceholder == false }
        layers().forEach { $0.removeAllAnimations() }
        let count = host.textView.renderer.drawCount
        await host.wait {
            // Without a display, nothing asks the layers for their pixels.
            layers().forEach { $0.displayIfNeeded() }
            return host.textView.renderer.drawCount > count + 5
        }
        #expect(host.textView.renderer.drawCount > count + 5)
        #expect(layers().allSatisfy { $0.animationKeys() == nil })
    }

    private func redArea(in host: HostedTextView) -> CGRect {
        let view = host.textView
        return TestImage(size: view.bounds.size) { view.layer.render(in: $0) }
            .bounds { red, green, _, alpha in alpha > 200 && red > 200 && green < 50 }
    }
}
#endif
