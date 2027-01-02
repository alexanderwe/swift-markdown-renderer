#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

/// Context menus and taps on links and images.
@MainActor
struct UIKitItemTests {
    private final class ItemDelegate: MarkdownTextViewDelegate {
        // MARK: - Public Properties
        var menu: (MarkdownItemContent, [UIMenuElement]) -> UIMenu? = { _, _ in nil }
        /// Without an action of its own, the delegate returns the one of the view.
        var action: UIAction?
        private(set) var suggestedTitles: [[String]] = []
        private(set) var asked: [MarkdownItemContent] = []

        // MARK: - Methods
        func markdownTextView(
            _: MarkdownTextView,
            menuFor item: AnyMarkdownTextItem,
            suggestedActions: [UIMenuElement],
        ) -> UIMenu? {
            suggestedTitles.append(suggestedActions.map(\.title))
            return menu(item.content, suggestedActions)
        }

        func markdownTextView(
            _: MarkdownTextView,
            primaryActionFor item: AnyMarkdownTextItem,
            defaultAction: UIAction?,
        ) -> UIAction? {
            asked.append(item.content)
            return action ?? defaultAction
        }
    }

    @Observable
    final class PreviewModel {
        var height: CGFloat = 80
    }

    private struct GrowingPreview: View {
        // MARK: - Public Properties
        let model: PreviewModel

        // MARK: - Subviews
        var body: some View { Color.red.frame(width: 120, height: model.height) }
    }

    /// A click of a pointer.
    private final class Click: UIEvent {
        // MARK: - Public Properties
        private let button: UIEvent.ButtonMask
        private let keys: UIKeyModifierFlags

        override var type: UIEvent.EventType { .touches }
        override var buttonMask: UIEvent.ButtonMask { button }
        override var modifierFlags: UIKeyModifierFlags { keys }

        // MARK: - Initializers
        init(_ button: UIEvent.ButtonMask, keys: UIKeyModifierFlags = []) {
            self.button = button
            self.keys = keys
            super.init()
        }
    }

    // MARK: - Private Properties
    private let host = HostedTextView("""
    See [the docs](https://example.com) or this

    [![photo](photo.png)](https://photo.com)

    ![icon](icon.png)
    """)
    private let delegate = ItemDelegate()

    private var view: MarkdownTextView { host.textView }
    private var text: NSString { view.document.text as NSString }

    // MARK: - Initializers
    init() {
        view.delegate = delegate
        delegate.menu = { _, suggestedActions in UIMenu(children: suggestedActions + [UIAction(title: "Save") { _ in }]) }
    }

    // MARK: - Methods
    private func point(at offset: Int) throws -> CGPoint {
        let rect = try #require(view.controller.layout.textRects(for: NSRange(location: offset, length: 1)).first)
        return CGPoint(x: rect.midX, y: rect.midY)
    }

    private func titles(at offset: Int) -> [String]? {
        view.contextMenu(for: view.textItems(at: offset))?.menu.children.map(\.title)
    }

    private func textElements(in otherView: MarkdownTextView? = nil) -> [UIKitTextElement] {
        let view = otherView ?? view
        return (0 ..< view.accessibilityElementCount())
            .compactMap { view.accessibilityElement(at: $0) as? UIKitUnitElement }
            .flatMap { $0.accessibilityElements ?? [] }
            .compactMap { $0 as? UIKitTextElement }
    }

    // MARK: Menu
    @Test("The menu for a link starts with the usual commands, and the one for an image is empty")
    func suggestedActions() {
        #expect(titles(at: text.range(of: "docs").location) == ["Open Link", "Copy Link", "Share Link…", "Save"])
        #expect(titles(at: text.length - 1) == ["Save"])
        let menu = view.contextMenu(for: view.textItems(at: text.range(of: "docs").location))?.menu
        #expect(menu?.children.prefix(3).map { ($0 as? UIAction)?.identifier }
            == [.markdownOpenLink, .markdownCopyLink, .markdownShareLink])
    }

    @Test("An image that is a link is asked for first, and its link second")
    func linkedImages() {
        delegate.menu = { content, actions in if case .link = content { UIMenu(children: actions) } else { nil } }
        #expect(titles(at: text.range(of: "\u{FFFC}").location) == ["Open Link", "Copy Link", "Share Link…"])
        #expect(delegate.suggestedTitles == [[], ["Open Link", "Copy Link", "Share Link…"]])
    }

    @Test("Only views that could have a menu get the interaction for it")
    func interactionIsAddedIfNeeded() throws {
        func hasInteraction(_ view: MarkdownTextView) -> Bool {
            view.prepareForTouches()
            return view.interactions.contains { $0 is UIContextMenuInteraction }
        }
        #expect(hasInteraction(view))
        let plain = MarkdownView("[a](https://a.com)")
        #expect(try !hasInteraction(#require(HostedView(plain).textView)))
        #expect(try hasInteraction(#require(HostedView(plain.markdownContextMenu(for: .link) { _ in }).textView)))
    }

    @Test("A secondary click on an item with a menu does not reach the view that selects text")
    func secondaryClicks() throws {
        let link = try point(at: text.range(of: "docs").location)
        let plain = try point(at: text.range(of: "this").location)
        _ = view.hitTest(link, with: nil)
        let selectionView = try #require(view.selectionView)
        for click in [Click(.secondary), Click(.primary, keys: .control)] {
            #expect(view.hitTest(link, with: click) === view)
            #expect(view.hitTest(plain, with: click) === selectionView)
        }
        #expect(view.hitTest(link, with: Click(.primary)) === selectionView)
        delegate.menu = { _, _ in nil }
        #expect(view.hitTest(link, with: Click(.secondary)) === selectionView)
    }

    // MARK: Preview
    @Test("A preview has the size of its content, and an empty one leaves the item itself")
    func previews() throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com) [b](https://b.com)"))
                .markdownContextMenu(for: .link) { _ in
                    MarkdownMenuButton("Save") {}
                } preview: { item in
                    if item.range.location == 0 { Color.red.frame(width: 120, height: 80) }
                },
        )
        let view = try #require(host.textView)
        let delegate = try #require(view.delegate)
        let (first, second) = try (#require(view.textItems(at: 0).first), #require(view.textItems(at: 2).first))
        #expect(delegate.markdownTextView(view, previewFor: first)?.preferredContentSize == CGSize(width: 120, height: 80))
        #expect(delegate.markdownTextView(view, previewFor: second) == nil)
    }

    @Test("A preview grows together with its content, and becomes smaller if there is not enough space")
    func previewsGrow() async throws {
        let model = PreviewModel()
        let controller = try #require(UIKitPreviewController(
            AnyView(GrowingPreview(model: model)), environment: nil, availableSize: CGSize(width: 300, height: 600),
        ))
        #expect(controller.preferredContentSize == CGSize(width: 120, height: 80))
        let window = UIWindow.withoutScene()
        window.frame = CGRect(x: 0, y: 0, width: 120, height: 80)
        window.rootViewController = controller
        window.isHidden = false
        model.height = 160
        // The window stays as it is, so in the end there is only space for half of the preview.
        for _ in 0 ..< 300 where controller.scale == 1 {
            controller.view.setNeedsLayout()
            controller.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(controller.preferredContentSize == CGSize(width: 120, height: 160))
        #expect(controller.scale == 0.5)
        window.isHidden = true
    }

    // MARK: VoiceOver
    @Test("VoiceOver offers the commands of links and images as actions")
    func accessibilityActions() throws {
        let elements = textElements()
        let link = try #require(elements.first { $0.accessibilityTraits.contains(.link) })
        #expect(link.accessibilityCustomActions?.map(\.name) == ["Open Link", "Copy Link", "Share Link…", "Save"])
        #expect(elements.last?.accessibilityCustomActions?.map(\.name) == ["Save"])
        #expect(elements.first?.accessibilityCustomActions?.isEmpty == true)
    }

    @Test("The only image between words belongs to the text around it, but several ones would be ambiguous", arguments: [
        ("One ![a](a.png) image", ["Save"]),
        ("One ![a](a.png) and ![b](b.png) another", []),
        ("![a](a.png) One and ![b](b.png) another", []),
    ])
    func imagesBetweenWords(source: String, names: [String]) {
        view.document = MarkdownDocument(parsing: source)
        #expect(textElements().first?.accessibilityCustomActions?.map(\.name) == names)
        // The primary action comes first, and has the title of the app.
        delegate.action = UIAction(title: "Show") { _ in }
        #expect(textElements().first?.accessibilityCustomActions?.map(\.name) == (names.isEmpty ? [] : ["Show"] + names))
        delegate.action = UIAction { _ in }
        #expect(textElements().first?.accessibilityCustomActions?.map(\.name) == (names.isEmpty ? [] : ["a"] + names))
    }

    @Test("VoiceOver says whether a command is turned on")
    func statesOfCommands() {
        delegate.menu = { _, _ in
            UIMenu(children: [UIAction(title: "On", state: .on) { _ in }, UIAction(title: "Off", state: .off) { _ in }])
        }
        #expect(textElements().last?.accessibilityCustomActions?.map(\.name) == ["On, Checked", "Off"])
    }

    @Test("The cell of a table only has the commands of a link if there is no second one", arguments: [
        ("[a](https://a.com)", true), ("See [a](https://a.com)", true), ("[a](https://a.com) [b](https://b.com)", false),
    ])
    func linksInCells(cell: String, hasCommands: Bool) throws {
        view.document = MarkdownDocument(parsing: "| \(cell) |\n|---|")
        let table = try #require(view.accessibilityElement(at: 0) as? UIKitTableElement)
        let element = try #require(table.accessibilityElement(at: 0) as? UIKitCellElement)
        #expect(element.accessibilityCustomActions?.map(\.name).contains("Save") == hasCommands)
    }

    @Test("An image is a button for VoiceOver if SwiftUI has an action for it", arguments: [true, false])
    func traitsOfImages(hasAction: Bool) throws {
        let view = MarkdownView(MarkdownDocument(parsing: "![icon](icon.png)"))
        let host = HostedView(hasAction ? AnyView(view.markdownPrimaryAction(for: .image) { _ in }) : AnyView(view))
        let textView = try #require(host.textView)
        let element = try #require(textElements(in: textView).first)
        #expect(element.accessibilityTraits == (hasAction ? [.image, .button] : .image))
    }

    // MARK: Taps
    @Test("Activating a link or an image with VoiceOver performs the action of the delegate")
    func activation() throws {
        var count = 0
        delegate.action = UIAction { _ in count += 1 }
        let elements = textElements()
        let image = try #require(elements.last)
        #expect(try #require(elements.first { $0.accessibilityTraits.contains(.link) }).accessibilityActivate())
        #expect(image.accessibilityActivate())
        #expect(count == 2)
        #expect(image.accessibilityTraits == [.image, .button])
        delegate.action = nil
        #expect(!image.accessibilityActivate())
        #expect(image.accessibilityTraits == .image)
        #expect(count == 2)
    }
}
#endif
