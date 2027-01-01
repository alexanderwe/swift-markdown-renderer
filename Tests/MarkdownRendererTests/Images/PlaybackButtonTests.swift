#if !os(watchOS) && !os(tvOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UniformTypeIdentifiers
@testable import MarkdownRenderer

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct PlaybackButtonTests {
    // MARK: - Private Properties
    private nonisolated static let image = image(width: 200, height: 100)

    /// Every test has its own store, so an image that is paused here keeps playing in the other tests.
    private let store = AttachmentStore()

    #if canImport(UIKit)
    private let host: HostedTextView
    private var view: MarkdownTextView { host.textView }
    private var drawingCount: Int { view.renderer.drawCount }
    #else
    private let stage: TestStage
    private var view: MarkdownTextView { stage.view }
    private var drawingCount: Int { view.layers.units.values.reduce(0) { $0 + $1.drawingCount } }
    #endif

    private var button: PlaybackButton? { view.playbackButtons.values.first }

    /// The frame of the first image in the document.
    private var imageFrame: CGRect? {
        view.controller.layout.units.lazy.compactMap { unit in
            unit.content?.attachments.first.map { $0.frame.offsetBy(dx: unit.frame.minX, dy: unit.frame.minY) }
        }.first
    }

    // MARK: - Initializers
    init() {
        #if canImport(UIKit)
        host = HostedTextView("", controller: Self.controller(store: store))
        #else
        stage = TestStage("", controller: Self.controller(store: store))
        #endif
    }

    // MARK: - Methods
    /// Always uses the standard settings, so the tests also pass on a device with reduced motion.
    private static func controller(store: AttachmentStore) -> DocumentController {
        let controller = DocumentController(attachmentStore: store, accessibilityPreferences: AccessibilityPreferences())
        controller.imageLoader = MarkdownRemoteImageLoader()
        return controller
    }

    private nonisolated static func image(width: Int, height: Int, loopCount: Int = 0) -> String {
        let file = TestFile.animation(width: width, height: height, loopCount: loopCount)
        return "![A cat](data:image/gif;base64,\(file.base64EncodedString()))"
    }

    #if canImport(UIKit)
    private func press(_ button: PlaybackButton) { button.sendActions(for: .primaryActionTriggered) }
    private func layOut() { host.window.layoutIfNeeded() }
    private func display() { view.renderer.visibleLayers.forEach { $0.displayIfNeeded() } }
    #else
    private func press(_ button: PlaybackButton) { button.performClick(nil) }
    private func layOut() { stage.settle() }
    private func display() { view.layers.units.values.forEach { $0.layer.displayIfNeeded() } }
    #endif

    /// Shows a document and waits for its images.
    private func show(_ source: String) async throws {
        view.document = MarkdownDocument(parsing: source)
        repeat {
            try await Task.sleep(for: .milliseconds(2))
            layOut()
        } while view.controller.layout.units.contains { $0.content?.attachments.contains(where: \.isPlaceholder) ?? true }
        // Nothing is on screen here, so the layers have to be asked for their pixels.
        display()
    }

    /// Shows frames until a condition is met.
    private func play(until condition: () -> Bool) async throws {
        while !condition() {
            try await Task.sleep(for: .milliseconds(2))
            display()
        }
    }

    // MARK: Images with a button
    @Test("An animated image on its own has a button in its corner", arguments: [false, true])
    func imagesHaveAButton(isRightToLeft: Bool) async throws {
        view.updateStyle { $0.layoutDirection = isRightToLeft ? .rightToLeft : .leftToRight }
        try await show("Text\n\n\(Self.image)\n\nText")
        let (button, image) = try (#require(button), #require(imageFrame))
        #expect(view.playbackButtons.count == 1 && button.superview === view)
        #expect(image.size == CGSize(width: 200, height: 100) && image.contains(button.frame))
        #expect(isRightToLeft ? button.frame.minX == image.minX + 8 : button.frame.maxX == image.maxX - 8)
        #expect(button.frame.maxY == image.maxY - 8)
    }

    @Test("In lists and block quotes, an image on its own also has a button", arguments: ["- ", "> ", "1. - > "])
    func imagesInContainersHaveAButton(prefix: String) async throws {
        try await show(prefix + Self.image)
        #expect(view.playbackButtons.count == 1)
    }

    @Test("Images within text, images in tables and small images have no button", arguments: [
        "Text \(image)", "\(image) \(image)", "| A |\n|---|\n| \(image) |",
        image(width: 200, height: 80), image(width: 80, height: 200),
    ])
    func otherImagesHaveNoButton(source: String) async throws {
        try await show(source)
        #expect(view.playbackButtons.isEmpty)
    }

    @Test("An image that is a link has a button")
    func linkedImagesHaveAButton() async throws {
        try await show("[\(Self.image)](https://example.com)")
        let button = try #require(button)
        #expect(view.playbackButtons.count == 1)
        #expect(view.controller.layout.link(at: CGPoint(x: button.frame.midX, y: button.frame.midY)) != nil)
    }

    @Test("An image with a single frame has no button")
    func stillImagesHaveNoButton() async throws {
        let file = TestFile.image(width: 200, height: 100, type: .gif)
        try await show("![A cat](data:image/gif;base64,\(file.base64EncodedString()))")
        #expect(imageFrame?.width == 200 && view.playbackButtons.isEmpty)
    }

    @Test("The theme can hide the button")
    func themesHideTheButton() async throws {
        try await show(Self.image)
        #expect(view.playbackButtons.count == 1)
        view.theme.image.showsPlaybackButton = false
        layOut()
        #expect(view.playbackButtons.isEmpty && !view.subviews.contains { $0 is PlaybackButton })
    }

    @Test("Buttons only exist near the visible area")
    func buttonsAreRemoved() async throws {
        try await show(Self.image + String(repeating: "\n\nText", count: 300))
        #expect(view.playbackButtons.count == 1)
        #if canImport(UIKit)
        host.scroll(to: 6000)
        #else
        stage.scroll(to: 6000)
        #endif
        #expect(view.playbackButtons.isEmpty && !view.subviews.contains { $0 is PlaybackButton })
    }

    // MARK: Stopping and playing
    @Test("The button pauses the image and plays it again")
    func theButtonStopsTheImage() async throws {
        try await show(Self.image)
        let count = drawingCount
        try await play { drawingCount > count + 3 }
        let (button, place) = try (#require(button), #require(view.playbackButton(at: 0)?.place))
        press(button)
        #expect(view.controller.attachments.playbackState(at: place) == .stopped)
        display()
        let stopped = drawingCount
        try await Task.sleep(for: .milliseconds(200))
        display()
        #expect(drawingCount == stopped)
        press(button)
        #expect(view.controller.attachments.playbackState(at: place) == .playing && self.button === button)
        try await play { drawingCount > stopped + 3 }
    }

    @Test("If the same image appears twice, the button only pauses its own copy")
    func theButtonStopsOnlyItsImage() async throws {
        try await show(Self.image + "\n\n" + Self.image)
        #expect(view.playbackButtons.count == 2)
        let ids = view.document.segments.map(\.id)
        try press(#require(view.playbackButtons[ids[0]]))
        #expect(view.playbackButton(at: 0)?.state == .stopped)
        #expect(view.playbackButton(at: view.document.segments[1].textRange.location)?.state == .playing)
        let count = drawingCount
        try await play { drawingCount > count + 6 }
    }

    @Test("An image plays again in another document, even at the same place")
    func otherDocumentsAreNotStopped() async throws {
        try await show(Self.image + "\n\nText")
        try press(#require(button))
        try await show(Self.image + "\n\nOther text")
        #expect(view.playbackButton(at: 0)?.state == .playing)
        let count = drawingCount
        try await play { drawingCount > count + 3 }
        try await show(Self.image + "\n\nText")
        #expect(view.playbackButton(at: 0)?.state == .stopped)
    }

    @Test("If the settings stop all images, the button still plays a single one")
    func theButtonPlaysASingleImage() async throws {
        view.accessibilityPreferences.reducesMotion = true
        try await show(Self.image)
        let count = drawingCount
        try await Task.sleep(for: .milliseconds(200))
        display()
        #expect(drawingCount == count)
        try press(#require(button))
        try await play { drawingCount > count + 3 }
    }

    @Test("At the end of the animation, the button offers to play it again")
    func theButtonPlaysAgain() async throws {
        try await show(Self.image(width: 200, height: 100, loopCount: 1))
        let title = { view.playbackButton(at: 0)?.title }
        #expect(title() == "Pause Animation")
        try await play { title() == "Play Animation" }
        try press(#require(button))
        #expect(title() == "Pause Animation")
        try await play { title() == "Play Animation" }
    }

    @Test("An image stays paused when its view leaves the window and another one shows the document")
    func imagesStayStopped() async throws {
        try await show(Self.image)
        try press(#require(button))
        view.removeFromSuperview()
        let other = MarkdownTextView(
            frame: CGRect(x: 0, y: 0, width: 300, height: 300),
            controller: Self.controller(store: store),
        )
        other.document = view.document
        other.controller.updateLayout(width: 300)
        #expect(other.playbackButton(at: 0)?.state == .stopped)
    }

    // MARK: Accessibility
    #if canImport(UIKit)
    @Test("On an image that is a link, VoiceOver opens the link and also offers the action")
    func voiceOverHasAnActionAtLinks() async throws {
        try await show("[\(Self.image)](https://example.com)")
        let unit = try #require(view.accessibilityElement(at: 0) as? UIAccessibilityElement)
        let image = try #require(unit.accessibilityElements?.first as? UIAccessibilityElement)
        #expect(unit.accessibilityElements?.count == 1 && image.accessibilityTraits == [.image, .link])
        #expect(image.accessibilityCustomActions?.map(\.name) == ["Pause Animation"])
    }

    @Test("VoiceOver finds an action at the image, and no other element for the button")
    func voiceOverHasAnAction() async throws {
        try await show("Text\n\n" + Self.image)
        let unit = try #require(view.accessibilityElement(at: 1) as? UIAccessibilityElement)
        let image = try #require(unit.accessibilityElements?.first as? UIAccessibilityElement)
        #expect(unit.accessibilityElements?.count == 1 && image.accessibilityTraits.contains(.image))
        let action = try #require(image.accessibilityCustomActions?.first)
        #expect(image.accessibilityCustomActions?.count == 1 && action.name == "Pause Animation")
        #expect(action.actionHandler?(action) == true)
        #expect(image.accessibilityCustomActions?.map(\.name) == ["Play Animation"])
        let button = try #require(button)
        #expect(!button.isAccessibilityElement)
        #expect(button.accessibilityHitTest(CGPoint(x: 5, y: 5), event: nil) as? UIAccessibilityElement === image)
        let text = try #require(view.accessibilityElement(at: 0) as? UIAccessibilityElement)
        #expect((text.accessibilityElements?.first as? UIAccessibilityElement)?.accessibilityCustomActions?.isEmpty == true)
    }

    @Test("The button receives the touches in front of the text, in an area that is large enough for a finger")
    func theButtonReceivesTouches() async throws {
        try await show(Self.image)
        let button = try #require(button)
        #expect(button.alpha == 1)
        // The first touch adds the view for selecting text, which covers everything.
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY), with: nil) === button)
        #expect(view.selectionView != nil)
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY - 21), with: nil) === button)
        #expect(view.hitTest(CGPoint(x: button.frame.midX, y: button.frame.midY - 23), with: nil) !== button)
    }
    #else
    @Test("VoiceOver finds an action at the image, and no other element for the button")
    func voiceOverHasAnAction() async throws {
        try await show("Text\n\n" + Self.image)
        let children = try #require(view.accessibilityChildren())
        #expect(children.count == 2)
        let image = try #require(children.last as? UnitAccessibilityElement)
        let action = try #require(image.accessibilityCustomActions()?.first)
        #expect(image.accessibilityRole() == .image && action.name == "Pause Animation")
        #expect(action.handler?() == true)
        #expect(image.accessibilityCustomActions()?.map(\.name) == ["Play Animation"])
        #expect((children.first as? UnitAccessibilityElement)?.accessibilityCustomActions()?.isEmpty ?? true)
        let frame = try view.screenFrame(for: #require(view.document.segments.last).textRange)
        #expect(view.accessibilityHitTest(CGPoint(x: frame.maxX - 20, y: frame.minY + 20)) as? UnitAccessibilityElement === image)
    }

    @Test("The button receives the clicks in front of the text, and does not open a link", arguments: [false, true])
    func theButtonReceivesClicks(isLink: Bool) async throws {
        try await show(isLink ? "[\(Self.image)](https://example.com)" : Self.image)
        let delegate = TestDelegate()
        view.delegate = delegate
        var opened: [URL] = []
        view.openURL = { opened.append($0) }
        let (button, image) = try (#require(button), #require(imageFrame))
        let center = CGPoint(x: button.frame.midX, y: button.frame.midY)
        #expect(view.hitTest(view.convert(center, to: view.superview)) === button)
        button.performClick(nil)
        #expect(view.playbackButton(at: 0)?.state == .stopped && opened.isEmpty)
        try stage.click(at: CGPoint(x: image.minX + 20, y: image.midY))
        #expect(opened.count == (isLink ? 1 : 0) && view.playbackButton(at: 0)?.state == .stopped)
    }

    @Test("Only the button has a tooltip where it covers a link")
    func theButtonCoversTheTooltip() async throws {
        try await show("[\(Self.image)](https://example.com)")
        let (button, image) = try (#require(button), #require(imageFrame))
        press(button)
        func toolTip(at point: CGPoint) -> String { view.view(view, toolTip: 0, at: point, userData: nil) }
        #expect(toolTip(at: CGPoint(x: button.frame.midX, y: button.frame.midY)).isEmpty)
        #expect(toolTip(at: CGPoint(x: image.minX + 20, y: image.midY)) == "https://example.com")
        #expect(button.toolTip == "Play Animation")
    }

    @Test("On an image that is a link, VoiceOver also offers the action")
    func voiceOverHasAnActionAtLinks() async throws {
        try await show("[\(Self.image)](https://example.com)")
        let unit = try #require(view.accessibilityChildren()?.first as? UnitAccessibilityElement)
        let link = try #require(unit.links.first)
        #expect(link.accessibilityCustomActions()?.map(\.name) == ["Pause Animation"])
        #expect(link.accessibilityCustomActions()?.first?.handler?() == true)
        #expect(unit.accessibilityCustomActions()?.map(\.name) == ["Play Animation"])
    }

    @Test("While an image is playing, the button is only visible if the pointer is over it")
    func theButtonFollowsThePointer() async throws {
        try await show(Self.image + "\n\nText")
        let (button, image) = try (#require(button), #require(imageFrame))
        #expect(!button.isRevealed && button.alphaValue == 0)
        func move(to point: CGPoint) throws { try view.mouseMoved(with: stage.mouse(.mouseMoved, at: point)) }
        try move(to: CGPoint(x: image.minX + 5, y: image.minY + 5))
        #expect(button.isRevealed)
        try move(to: stage.point(at: "Text"))
        #expect(!button.isRevealed)
        press(button)
        #expect(button.isRevealed)
        press(button)
        #expect(!button.isRevealed)

        try move(to: CGPoint(x: button.frame.midX, y: button.frame.midY))
        #expect(button.isRevealed)
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: stage.window)
        #expect(!button.isRevealed)
    }

    @Test("The button is visible while it has the keyboard focus")
    func theButtonFollowsTheFocus() async throws {
        try await show(Self.image)
        let button = try #require(button)
        #expect(!button.isRevealed)
        stage.window.makeFirstResponder(button)
        guard stage.window.firstResponder === button else { return }
        while !button.isRevealed { try await Task.sleep(for: .milliseconds(5)) }
        stage.window.makeFirstResponder(nil)
        while button.isRevealed { try await Task.sleep(for: .milliseconds(5)) }
    }
    #endif
}
#endif
