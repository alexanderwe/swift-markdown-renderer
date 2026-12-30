#if os(tvOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitFocusTests {
    private func items(_ view: MarkdownTextView) -> [UIKitFocusItem] {
        view.focusItems(in: view.bounds).compactMap { $0 as? UIKitFocusItem }
    }

    @Test("The focus moves to links, and to blocks without any")
    func theFocusMovesToLinksAndBlocks() {
        let host = HostedTextView("# Title\n\nGo to [one](https://example.com/1) or [two](https://example.com/2).\n\n---\n\nEnd")
        let items = items(host.textView)
        #expect(items.map(\.link?.destination) == [nil, "https://example.com/1", "https://example.com/2", nil])
        #expect(items.allSatisfy { host.textView.bounds.contains($0.frame) && $0.frame.height > 10 })
    }

    @Test("The same place keeps its item, also while more text arrives")
    func theSamePlaceKeepsItsItem() {
        let host = HostedTextView("One\n\nTwo")
        let first = items(host.textView)
        #expect(items(host.textView) == first)
        host.textView.focusedItem = first.last
        host.textView.document = MarkdownDocument(parsing: "One\n\nTwo and more\n\nThree")
        host.window.layoutIfNeeded()
        #expect(items(host.textView).count == 3 && items(host.textView)[1] === first.last)
    }

    @Test("A block that is higher than the screen is focused in parts")
    func aHighBlockIsFocusedInParts() {
        let host = HostedTextView("```\n" + String(repeating: "line\n", count: 100) + "```")
        let items = items(host.textView)
        #expect(items.count > 3 && items.allSatisfy { $0.frame.height <= 400 })
        #expect(items.map(\.frame.minY) == items.map(\.frame.minY).sorted())
    }

    @Test("Wide code with the focus offers its edges as long as it can be scrolled there")
    func wideCodeOffersItsEdges() throws {
        let host = HostedTextView("Text\n\n```\n\(WideContentTests.wideLine)\n```")
        let view = host.textView
        func content() throws -> WideContent { try #require(view.controller.layout.wideContent(ofUnitAt: 1)) }
        func edges() -> [UIKitFocusEdge] { view.focusItems(in: view.bounds).compactMap { $0 as? UIKitFocusEdge } }
        #expect(edges().isEmpty)
        view.focusedItem = items(view).first
        #expect(edges().isEmpty)

        view.focusedItem = items(view).last
        #expect(edges().map(\.side) == [.right])
        try #require(edges().first).scroll()
        #expect(try content().offset > 100 && edges().map(\.side) == [.left, .right])
        let frame = try #require(view.focusedItem?.frame)
        #expect(edges()[0].frame.maxX < frame.minX && edges()[1].frame.minX > frame.maxX)
        #expect(try edges().allSatisfy { try content().frame.contains($0.frame) })

        while let right = edges().first(where: { $0.side == .right }) { right.scroll() }
        #expect(try content().offset == content().maximumOffset && edges().map(\.side) == [.left])
        edges().first?.scroll()
        #expect(try content().offset < content().maximumOffset)
    }

    @Test("A long table is focused in groups of whole rows")
    func aLongTableIsFocusedInGroupsOfRows() async {
        let host = HostedTextView(TestTables.generated(rows: 60))
        await host.wait { host.textView.controller.layout.isComplete }
        let layout = host.textView.controller.layout
        #expect(layout.isComplete)
        let items = items(host.textView)
        #expect(items.count > 3 && items.allSatisfy { $0.frame.height <= 400 })
        let rows = layout.units.flatMap { unit in
            ((unit.content as? TableUnitContent)?.cells ?? []).map { unit.frame.minY + $0.frame.minY }
        }
        #expect(items.allSatisfy { item in rows.contains { abs($0 - item.frame.minY) < 0.01 } })
        #expect(zip(items, items.dropFirst()).allSatisfy { abs($0.frame.maxY - $1.frame.minY) < 0.01 })
    }
}
#endif
