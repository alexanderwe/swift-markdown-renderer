#if os(tvOS)
import MarkdownRendererCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

/// What the remote of an Apple TV does with links and images.
@MainActor
struct UIKitFocusActionTests {
    private final class SelectPress: UIPress {
        override var type: UIPress.PressType { .select }
    }

    /// Presses the remote while the first item of a unit has the focus.
    private func press(unit index: Int, in view: MarkdownTextView) throws {
        let frame = view.controller.layout.units[index].frame
        let items = view.focusItems(in: frame.insetBy(dx: 0, dy: 1))
        let item: UIKitFocusItem = try #require(items.lazy.compactMap { $0 as? UIKitFocusItem }.first)
        view.focusedItem = item
        view.pressesEnded([SelectPress()], with: nil)
    }

    @Test("The remote performs the actions for links and for images on their own")
    func performsActions() throws {
        var pressed: [String] = []
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)\n\n![b](b.png)\n\nText"))
                .markdownPrimaryAction(for: .link) { pressed.append($0.content.destination) }
                .markdownPrimaryAction(for: .image) { pressed.append($0.content.source) },
        )
        let view = try #require(host.textView)
        for index in 0 ..< 3 { try press(unit: index, in: view) }
        #expect(pressed == ["https://a.com", "b.png"])
    }

    @Test("The menu belongs to the item with the focus, and other text has none")
    func menuOfFocusedItem() throws {
        let host = HostedView(
            MarkdownView(MarkdownDocument(parsing: "[a](https://a.com)\n\n![b](b.png)\n\n[![c](c.png)](https://c.com)\n\nText"))
                .markdownContextMenu(for: .link) { _ in MarkdownMenuButton("Link") {} }
                .markdownContextMenu(for: .image) { _ in MarkdownMenuButton("Image") {} },
        )
        let view = try #require(host.textView)
        let titles = try (0 ..< 4).map { index in
            try press(unit: index, in: view)
            return view.contextMenu(for: view.focusedTextItems)?.menu.children.map(\.title)
        }
        #expect(titles == [["Link"], ["Image"], ["Image"], nil])
    }
}
#endif
