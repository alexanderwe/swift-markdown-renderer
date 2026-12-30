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

    private func redArea(in host: HostedTextView) -> CGRect {
        let view = host.textView
        return TestImage(size: view.bounds.size) { view.layer.render(in: $0) }
            .bounds { red, green, _, alpha in alpha > 200 && red > 200 && green < 50 }
    }
}
#endif
