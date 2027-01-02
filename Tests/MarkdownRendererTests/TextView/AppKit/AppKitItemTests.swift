#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Context menus and clicks on links and images.
@MainActor
struct AppKitItemTests {
    private final class ItemDelegate: MarkdownTextViewDelegate {
        // MARK: - Public Properties
        var items: ([NSMenuItem], MarkdownItemContent) -> [NSMenuItem]? = { _, _ in nil }
        /// Without an action of its own, the delegate returns the one of the view.
        var hasAction = false
        private(set) var titles: [[String]] = []
        private(set) var clicked: [MarkdownItemContent] = []
        private(set) var textMenuCount = 0

        // MARK: - Methods
        func markdownTextView(
            _: MarkdownTextView,
            menuFor item: AnyMarkdownTextItem,
            suggestedItems: [NSMenuItem],
        ) -> NSMenu? {
            titles.append(suggestedItems.map(\.title))
            return items(suggestedItems, item.content).map { items in
                let menu = NSMenu()
                menu.items = items
                return menu
            }
        }

        func markdownTextView(_: MarkdownTextView, menu: NSMenu, for _: NSEvent, at _: Int) -> NSMenu? {
            textMenuCount += 1
            return menu
        }

        func markdownTextView(
            _: MarkdownTextView,
            primaryActionFor item: AnyMarkdownTextItem,
            defaultAction: (@MainActor () -> Void)?,
        ) -> (@MainActor () -> Void)? {
            guard hasAction else { return defaultAction }
            return { [weak self] in self?.clicked.append(item.content) }
        }
    }

    /// A view around the text that reacts to clicks, such as a row that can be selected.
    private final class ClickableView: NSView {
        // MARK: - Public Properties
        private(set) var events: [NSEvent.EventType] = []
        /// Whether the view waits until the button is released, as a table does.
        var isWaiting = false

        // MARK: - Methods
        override func mouseDown(with event: NSEvent) {
            events.append(event.type)
            guard isWaiting else { return }
            let next = window?.nextEvent(matching: .leftMouseUp, until: nil, inMode: .eventTracking, dequeue: true)
            if let next { events.append(next.type) }
        }

        override func mouseDragged(with event: NSEvent) { events.append(event.type) }
        override func mouseUp(with event: NSEvent) { events.append(event.type) }
    }

    // MARK: - Private Properties
    private let stage =
        TestStage("See [the docs](https://example.com) or this\n\n[![photo](photo.png)](https://photo.com)\n\n![icon](icon.png)")
    private let delegate = ItemDelegate()
    private let imageOffset: Int

    // MARK: - Initializers
    init() {
        imageOffset = (stage.view.document.text as NSString).length - 1
        stage.view.pasteboard = .withUniqueName()
        stage.view.openURL = { _ in }
        stage.view.delegate = delegate
    }

    // MARK: - Methods
    private func point(at offset: Int) throws -> CGPoint {
        let rect = try #require(stage.view.controller.layout.textRects(for: NSRange(location: offset, length: 1)).first)
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    private func menu(at point: CGPoint) throws -> NSMenu? {
        try stage.view.menu(for: stage.mouse(.rightMouseDown, at: point))
    }

    private func menuItem(_ title: String) -> NSMenuItem {
        NSMenuItem(title: title, action: nil, keyEquivalent: "")
    }

    // MARK: Menu
    @Test("The menu for a link contains the usual commands, and leaves the selection alone")
    func theMenuForLinks() throws {
        stage.view.selectedRange = stage.range(of: "this")
        delegate.items = { [self] suggestedItems, _ in suggestedItems + [menuItem("Save")] }
        let menu = try #require(try menu(at: stage.point(at: "docs")))
        #expect(menu.items.map(\.title) == ["Open Link", "Copy Link", "Share…", "Save"])
        #expect(menu.items.prefix(3).map(\.identifier) == [.markdownOpenLink, .markdownCopyLink, .markdownShareLink])
        #expect(!menu.automaticallyInsertsWritingToolsItems)
        #expect(stage.view.selectedRange == stage.range(of: "this"))
        #expect(delegate.textMenuCount == 0)
    }

    @Test("Without a menu for the item, the one for the text appears as before")
    func withoutMenuForItem() throws {
        let menu = try #require(try menu(at: stage.point(at: "docs")))
        #expect(menu.items.map(\.title).prefix(3) == ["Open Link", "Copy Link", ""])
        #expect(delegate.textMenuCount == 1)
        delegate.items = { _, _ in [] }
        #expect(try #require(try self.menu(at: stage.point(at: "docs"))).items.count == menu.items.count)
        _ = try self.menu(at: stage.point(at: "this"))
        #expect(delegate.titles.count == 2)
    }

    @Test("An image that is a link is asked for first, and its link second")
    func linkedImages() throws {
        let offset = stage.range(of: "\u{FFFC}").location
        _ = try menu(at: point(at: offset))
        #expect(delegate.titles == [[], ["Open Link", "Copy Link", "Share…"]])
        delegate.items = { [self] _, content in if case .image = content { [menuItem("Save Image")] } else { nil } }
        #expect(try menu(at: point(at: offset))?.items.map(\.title) == ["Save Image"])
    }

    // MARK: Clicks
    @Test("A click on an image tells the delegate, and otherwise does the same as elsewhere")
    func clicksOnImages() throws {
        stage.view.selectedRange = stage.range(of: "this")
        try stage.click(at: point(at: imageOffset))
        #expect(stage.view.selectedRange == nil)
        delegate.hasAction = true
        stage.view.selectedRange = stage.range(of: "this")
        try stage.click(at: point(at: imageOffset))
        #expect(stage.view.selectedRange == stage.range(of: "this"))
        #expect(delegate.clicked.count == 1)
        try stage.click(at: point(at: imageOffset), clicks: 2)
        #expect(delegate.clicked.count == 1)
    }

    /// Only an action in SwiftUI decides after the click whether it wants it.
    @Test("Without a selection, the view around the text receives a click on an image that the app does not want", arguments: [
        true, false,
    ])
    func clicksReachOtherViews(isWaiting: Bool) throws {
        var (clicks, isHandled) = (0, false)
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "![icon](icon.png)"))
                .markdownPrimaryAction(for: .image) { _ in
                    clicks += 1
                    return isHandled ? .handled : .systemAction
                },
        )
        // The coordinator belongs to the view of SwiftUI, which has to stay.
        try withExtendedLifetime(host) {
            stage.view.delegate = try #require(host.textView?.delegate)
            let parent = ClickableView(frame: stage.view.frame)
            parent.isWaiting = isWaiting
            stage.view.nextResponder = parent
            stage.window.contentView?.addSubview(parent)
            stage.view.isSelectable = false
            let image = try point(at: imageOffset)
            try stage.click(at: image)
            #expect(parent.events == [.leftMouseDown, .leftMouseUp])
            #expect(clicks == 1)
            isHandled = true
            try stage.click(at: image)
            #expect(parent.events.count == 2 && clicks == 2)
        }
    }

    @Test("Dragging the mouse across an image still selects text")
    func draggingAcrossImages() throws {
        delegate.hasAction = true
        let start = try point(at: imageOffset)
        try stage.drag(from: start, to: [CGPoint(x: start.x, y: start.y - 10), stage.point(at: "this")])
        #expect(delegate.clicked.isEmpty)
        #expect(try #require(stage.view.selectedRange).contains(stage.range(of: "this").location))
    }

    @Test("The delegate can handle a click on a link itself, also with VoiceOver")
    func clicksOnLinks() throws {
        var opened: [URL] = []
        stage.view.openURL = { opened.append($0) }
        delegate.hasAction = true
        try stage.click(at: stage.point(at: "docs"))
        #expect(delegate.clicked.count == 1 && opened.isEmpty)
        let link = try #require(stage.view.links.first)
        #expect(stage.view.accessibilityElement(for: link)?.accessibilityPerformPress() == true)
        #expect(delegate.clicked.count == 2)
    }

    @Test("VoiceOver can press an image if that does something, but no text")
    func pressingImagesWithVoiceOver() throws {
        let press = #selector(NSAccessibilityElement.accessibilityPerformPress)
        let elements = try #require(stage.view.accessibilityChildren()).compactMap { $0 as? UnitAccessibilityElement }
        let (text, image) = try (#require(elements.first), #require(elements.last))
        #expect(!image.isAccessibilitySelectorAllowed(press) && !image.accessibilityPerformPress())
        delegate.hasAction = true
        #expect(!text.isAccessibilitySelectorAllowed(press) && !text.accessibilityPerformPress())
        #expect(image.isAccessibilitySelectorAllowed(press))
        #expect(image.accessibilityPerformPress())
        #expect(delegate.clicked.count == 1)
        stage.view.delegate = nil
        #expect(!image.isAccessibilitySelectorAllowed(press))
    }

    @Test("VoiceOver offers the action of an image between words, if it is the only one", arguments: [
        ("One ![a cat](a.png) image", ["a cat"]), ("An ![](a.png) image", ["Image"]),
        ("One ![a](a.png) and ![b](b.png) another", []), ("No image", []),
    ])
    func imagesBetweenWords(source: String, names: [String]) throws {
        stage.view.document = MarkdownDocument(parsing: source)
        let element = try #require(stage.view.accessibilityChildren()?.first as? UnitAccessibilityElement)
        #expect(element.accessibilityCustomActions()?.isEmpty != false)
        delegate.hasAction = true
        let actions = element.accessibilityCustomActions() ?? []
        #expect(actions.map(\.name) == names)
        #expect(actions.allSatisfy { $0.handler?() == true })
        #expect(delegate.clicked.count == names.count)
    }

    @Test("The pointer shows whether a click on an image does something")
    func pointerAboveImages() throws {
        let image = try point(at: imageOffset)
        #expect(stage.view.cursor(at: image) == .iBeam)
        delegate.hasAction = true
        #expect(stage.view.cursor(at: image) == .pointingHand)
        #expect(delegate.clicked.isEmpty)
    }

    @Test("The pointer shows that an image can be clicked if SwiftUI has an action for it", arguments: [true, false])
    func pointerOnImages(hasAction: Bool) throws {
        let view = MarkdownView(MarkdownDocument(parsing: "![icon](icon.png)"))
        let host = HostedView(hasAction ? AnyView(view.markdownPrimaryAction(for: .image) { _ in }) : AnyView(view))
        let textView = try #require(host.textView)
        let rect = try #require(textView.controller.layout.textRects(for: NSRange(location: 0, length: 1)).first)
        #expect(textView.cursor(at: CGPoint(x: rect.midX, y: rect.midY)) == (hasAction ? .pointingHand : .iBeam))
    }
}
#endif
