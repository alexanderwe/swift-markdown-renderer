#if os(tvOS)
import MarkdownCore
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

    @Test("A long table is focused in groups of whole rows")
    func aLongTableIsFocusedInGroupsOfRows() {
        let host = HostedTextView(TestTables.generated(rows: 60))
        host.textView.controller.updateLayout(width: 400, budget: .seconds(10))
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
