#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownCore
import SwiftUI
import Testing
import UIKit
@testable import MarkdownRenderer

/// The menu for selected text, and what apps can change about it.
@MainActor
struct UIKitMenuTests {
    private final class MenuDelegate: MarkdownTextViewDelegate {
        var menu: (NSRange, [UIMenuElement]) -> UIMenu? = { _, _ in nil }

        func markdownTextView(
            _: MarkdownTextView,
            editMenuForTextIn range: NSRange,
            suggestedActions: [UIMenuElement],
        ) -> UIMenu? {
            menu(range, suggestedActions)
        }
    }

    /// The groups of the system in their usual order.
    private let suggestedActions = [
        UIMenu(identifier: .standardEdit, options: .displayInline, children: [UIAction(title: "Copy") { _ in }]),
        UIMenu(identifier: .lookup, options: .displayInline, children: [UIAction(title: "Look Up") { _ in }]),
    ]

    private func menu(of view: MarkdownTextView, for range: NSRange) throws -> UIMenu? {
        view.prepareForTouches()
        return try #require(view.selectionView).editMenu(for: UIKitTextRange(range), suggestedActions: suggestedActions)
    }

    private func textElements(_ view: MarkdownTextView) -> [UIKitTextElement] {
        (0 ..< view.accessibilityElementCount())
            .compactMap { view.accessibilityElement(at: $0) as? UIKitUnitElement }
            .flatMap { $0.accessibilityElements ?? [] }
            .compactMap { $0 as? UIKitTextElement }
    }

    // MARK: Pointer
    @Test("Only the interaction for text reacts to a secondary click")
    func secondaryClick() throws {
        let host = HostedTextView("Some text")
        host.textView.prepareForTouches()
        let view = try #require(host.textView.selectionView)
        // Another one would show its menu without selecting the word that was clicked.
        #expect(!view.interactions.contains { ($0 as? UIEditMenuInteraction)?.delegate === view })
    }

    // MARK: Delegate
    @Test("The delegate gets the range, the actions of a link and those of the system")
    func theDelegateGetsAllActions() throws {
        let host = HostedTextView("Go [to this page](https://example.com) now")
        let delegate = MenuDelegate()
        host.textView.delegate = delegate
        let range = NSRange(location: 6, length: 4)
        var known: (range: NSRange, actions: [UIMenuElement])?
        delegate.menu = { known = ($0, $1); return nil }
        #expect(try menu(of: host.textView, for: range)?.children.count == 5)
        #expect(known?.range == range && known?.actions.count == 5)
        #expect(known?.actions.suffix(2) == suggestedActions)
    }

    @Test("Without a menu of the delegate, the one of the system stays")
    func theMenuOfTheSystem() throws {
        let host = HostedTextView("Some text")
        let range = NSRange(location: 0, length: 4)
        #expect(try menu(of: host.textView, for: range) == nil)
        let delegate = MenuDelegate()
        host.textView.delegate = delegate
        #expect(try menu(of: host.textView, for: range) == nil)
        let own = UIMenu(children: [UIAction(title: "Only this") { _ in }])
        delegate.menu = { _, _ in own }
        #expect(try menu(of: host.textView, for: range) === own)
        #expect(try menu(of: host.textView, for: NSRange(location: 2, length: 0)) == nil)
    }

    // MARK: SwiftUI
    @Test("The items of the modifier come after Copy")
    func theItemsOfTheModifier() throws {
        var chosen: [String] = []
        let host = HostedView(MarkdownView("Hello [world](https://example.com)").markdownEditMenu { selection in
            MarkdownMenuButton("Quote", systemImage: "text.quote") { chosen.append(selection.text) }
            MarkdownMenuButton("Delete", role: .destructive) {}.disabled()
            MarkdownMenu("More", systemImage: "folder") { MarkdownMenuButton("Nested") { chosen.append("nested") } }
        })
        let view = try #require(host.textView)
        let text = try #require(try menu(of: view, for: NSRange(location: 0, length: 5)))
        #expect(text.children.first == suggestedActions[0] && text.children.last == suggestedActions[1])
        #expect(text.children.count == 3)
        let group = try #require(text.children[1] as? UIMenu)
        #expect(group.options.contains(.displayInline) && group.children.map(\.title) == ["Quote", "Delete", "More"])
        #expect(group.children[0].image != nil && group.children[2].image != nil)
        let delete = try #require(group.children[1] as? UIAction)
        #expect(delete.attributes == [.destructive, .disabled])
        group.actions.first?.performWithSender(nil, target: nil)
        (group.children[2] as? UIMenu)?.actions.first?.performWithSender(nil, target: nil)
        #expect(chosen == ["Hello", "nested"])

        let link = try #require(try menu(of: view, for: NSRange(location: 6, length: 5)))
        #expect(link.children.prefix(4).map(\.title) == ["Open Link", "Copy Link", "Share Link…", ""])
        #expect(link.children[3] == suggestedActions[0] && (link.children[4] as? UIMenu)?.children.first?.title == "Quote")
    }

    // MARK: VoiceOver
    @Test("VoiceOver offers the actions that can be performed for each text and cell")
    func voiceOverOffersTheActions() throws {
        var chosen: [String] = []
        let source = "First *paragraph*\n\n| A | |\n|---|---|\n| [Cell](https://a.b) [2](https://a.b) | B |"
        let host = HostedView(MarkdownView(source).markdownEditMenu { selection in
            MarkdownMenuButton("Quote", systemImage: "text.quote") { chosen.append(selection.text) }
            MarkdownMenuButton("Unavailable") {}.disabled()
            MarkdownMenu("Rewrite") { MarkdownMenuButton("Shorter") { chosen.append("Shorter: \(selection.text)") } }
        })
        let view = try #require(host.textView)
        let actions = try #require(textElements(view).first?.accessibilityCustomActions)
        #expect(actions.map(\.name) == ["Quote", "Rewrite, Shorter"])
        #expect(actions.allSatisfy { $0.category == UIAccessibilityCustomAction.editCategory })
        for action in actions { #expect(action.actionHandler?(action) == true) }
        #expect(chosen == ["First paragraph", "Shorter: First paragraph"])

        let table = try #require(view.accessibilityElement(at: 1) as? UIKitTableElement)
        func names(row: Int, column: Int) -> [String]? {
            table.cell(at: AccessibleTable.Position(row: row, column: column))?.accessibilityCustomActions?.map(\.name)
        }
        #expect(names(row: 0, column: 0) == ["Quote", "Rewrite, Shorter"])
        // There is nothing to quote in an empty cell.
        #expect(names(row: 0, column: 1) == [])
        #expect(names(row: 1, column: 0) == ["Cell", "2", "Quote", "Rewrite, Shorter"])
    }

    @Test("VoiceOver only gets the actions of the app, and none if text cannot be selected")
    func voiceOverOnlyGetsTheActionsOfTheApp() {
        let host = HostedTextView("Go to [this page](https://example.com)")
        #expect(textElements(host.textView).allSatisfy { $0.accessibilityCustomActions?.isEmpty == true })
        let delegate = MenuDelegate()
        host.textView.delegate = delegate
        delegate.menu = { _, actions in UIMenu(children: actions + [UIAction(title: "Quote") { _ in }]) }
        #expect(textElements(host.textView).map { $0.accessibilityCustomActions?.map(\.name) } == [["Quote"], ["Quote"]])
        host.textView.isSelectable = false
        #expect(textElements(host.textView).allSatisfy { $0.accessibilityCustomActions?.isEmpty == true })
    }
}
#endif
