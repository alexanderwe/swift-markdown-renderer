// The views for watchOS are only part of other platforms in debug builds.
#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Taps on links and images on watchOS.
@MainActor
struct StackedItemTests {
    private let action = MarkdownItemAction()

    /// Returns the links of a document as they are shown, in reading order.
    private func links(in items: StackedItems) -> [URL] {
        items.document.segments.flatMap { segment -> [URL] in
            let inlines: [MarkdownInline] =
                switch items.marking(segment).content {
                case let .paragraph(inlines), let .heading(_, inlines): inlines
                case let .table(chunk): Array(chunk.rows.joined().joined())
                default: []
                }
            let text = AttributedString(inlines, font: .body, theme: .default)
            return text.runs[AttributeScopes.FoundationAttributes.LinkAttribute.self].compactMap { url, _ in url }
        }
    }

    private func items(_ source: String, for kinds: ItemKind...) -> StackedItems {
        var actions = ItemHandlers<MarkdownItemAction>()
        for kind in kinds { actions.set(action, for: kind) }
        return StackedItems(document: MarkdownDocument(parsing: source), actions: actions)
    }

    @Test("A tap leads to the right link, even if several ones have the same address")
    func findsTappedLink() {
        var tapped: [String] = []
        action.perform = { item in
            tapped.append((item.document.text as NSString).substring(with: item.range))
            return .handled
        }
        let items = items("""
        # 😀 [one](https://a.com/?b=1&c=ä)

        *[two](https://a.com)* and [**th**ree](https://a.com)

        | [four](https://a.com) | x |
        |---|---|
        | y | [five](https://a.com) |
        """, for: .link(scheme: nil))
        let links = links(in: items)
        #expect(links.allSatisfy { items.performAction(for: $0) == nil })
        #expect(tapped == ["one", "two", "three", "four", "five"])
        #expect(links.map(StackedItems.destination).last?.absoluteString == "https://a.com")
    }

    @Test("Links without an action keep their address, and a text cannot pretend to have one")
    func otherLinks() {
        let items = items("[a](https://a.com) [b](mailto:b@b.com) [c](markdown-renderer-item:0)", for: .link(scheme: "mailto"))
        var count = 0
        action.perform = { _ in
            count += 1
            return .handled
        }
        let links = links(in: items)
        #expect(links.map(items.performAction) == [links[0], nil, links[2]])
        #expect(links.first?.absoluteString == "https://a.com")
        #expect(count == 1)
    }

    @Test("An action can leave a link to the permission, which then gets its real address")
    func actionsCanContinue() {
        let items = items("[a](https://a.com) [b](https://b.com)", for: .any)
        var opened: [URL] = []
        action.perform = { $0.range.location == 0 ? .systemAction : .handled }
        let openURL = OpenURLAction { opened.append($0); return .handled }
        for isAllowed in [true, false] {
            let permission = MarkdownLinkPermission()
            permission.allows = { _ in isAllowed }
            let action = openURL.asking(permission, items: items)
            links(in: items).forEach { action($0) }
        }
        #expect(opened.map(\.absoluteString) == ["https://a.com"])
    }

    @Test("Only images have the action for images")
    func images() throws {
        var tapped: [MarkdownItemContent] = []
        action.perform = { item in
            tapped.append(item.content)
            return .handled
        }
        let items = items("![a](a.png)\n![b](b.png)", for: .image(type: nil))
        let tap = try #require(items.action(forImageAt: 2, loader: nil))
        tap()
        #expect(tapped == [.image(MarkdownImage(source: "b.png", title: nil, alternativeText: "b"))])
        #expect(items.action(forImageAt: 1, loader: nil) == nil)
    }
}
#endif
