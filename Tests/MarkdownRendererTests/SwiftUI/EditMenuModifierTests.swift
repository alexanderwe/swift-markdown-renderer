#if !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The way from the modifier to the menu of the platform.
@MainActor
struct EditMenuModifierTests {
    @Observable
    final class Model {
        var count = 0
        @ObservationIgnored var chosen: [String] = []
        @ObservationIgnored var updates = 0
    }

    /// Creates another closure whenever the number changes.
    private struct Content: View {
        // MARK: - Public Properties
        let model: Model

        // MARK: - Subviews
        var body: some View {
            let count = model.count
            Reader(model: model)
                .markdownEditMenu { selection in
                    MarkdownMenuButton("Choose \(count)") { model.chosen.append("\(count) \(selection.plainText)") }
                }
        }
    }

    /// Is only updated if its environment changes.
    private struct Reader: View {
        // MARK: - Public Properties
        // This is not the usual order on purpose. With the environment first, SwiftUI updates the view once more when it compares
        // it for the first time, and the test counts the updates.
        let model: Model

        // MARK: - Environment Properties
        @Environment(\.markdownEditMenu) private var menu

        // MARK: - Subviews
        var body: some View {
            model.updates += 1
            return MarkdownView(MarkdownDocument(parsing: "Hello world")).opacity(menu == nil ? 0 : 1)
        }
    }

    private struct RemovingContent: View {
        // MARK: - Public Properties
        let model: Model

        // MARK: - Subviews
        var body: some View {
            MarkdownView("Hello world")
                .markdownEditMenu(removing: model.count.isMultiple(of: 2) ? [] : .copy)
                .markdownEditMenu(removing: [.share, .lookUp])
        }
    }

    @Test("The menu knows the current state, although a new closure updates no views")
    func theMenuKnowsTheCurrentState() async throws {
        let model = Model()
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        let range = NSRange(location: 6, length: 5)
        #expect(view.menuItems(for: range).map(\.title).contains("Choose 0"))
        let updates = model.updates
        model.count = 1
        await host.wait { view.menuItems(for: range).contains { $0.title == "Choose 1" } }
        let item = try #require(view.menuItems(for: range).first { $0.title == "Choose 1" })
        item.choose()
        #expect(model.chosen == ["1 world"])
        #expect(model.updates == updates)
    }

    @Test("The innermost modifier wins, and views in custom blocks inherit the menu with their own text")
    func theMenuIsInherited() async throws {
        let model = Model()
        let host = HostedView(
            MarkdownView("Outside\n\n```note\nInside\n```")
                .markdownBlockView(for: .codeBlock(language: "note")) { block in
                    MarkdownView(MarkdownDocument(parsing: block.content.code))
                }
                .markdownEditMenu { selection in
                    MarkdownMenuButton("Inner") { model.chosen.append(selection.plainText) }
                }
                .markdownEditMenu { _ in MarkdownMenuButton("Outer") {} },
        )
        await host.wait { host.textView?.nestedTextView != nil }
        let nested = try #require(host.textView?.nestedTextView)
        let items = nested.menuItems(for: NSRange(location: 0, length: 6))
        #expect(!items.contains { $0.title == "Outer" })
        try #require(items.first { $0.title == "Inner" }).choose()
        #expect(model.chosen == ["Inside"])
    }

    @Test("Without the modifier, or without items, the menu stays as it is")
    func withoutItemsTheMenuStaysAsItIs() throws {
        let range = NSRange(location: 0, length: 5)
        let standard = try #require(HostedView(MarkdownView("Hello world")).textView)
        let empty = try #require(HostedView(MarkdownView("Hello world").markdownEditMenu { _ in }).textView)
        #expect(standard.menuItems(for: range).map(\.title) == empty.menuItems(for: range).map(\.title))
    }

    @Test("Modifiers that remove commands add up, and can depend on the state")
    func removedCommandsAddUp() async throws {
        let model = Model()
        let host = HostedView(RemovingContent(model: model))
        let view = try #require(host.textView)
        #expect(view.removedMenuCommands == [.share, .lookUp])
        model.count = 1
        await host.wait { view.removedMenuCommands == [.share, .lookUp, .copy] }
        #expect(view.removedMenuCommands == [.share, .lookUp, .copy])
        model.count = 0
        await host.wait { view.removedMenuCommands == [.share, .lookUp] }
        #expect(view.removedMenuCommands == [.share, .lookUp])
    }

    @Test("Titles are in the language of the environment")
    func titlesAreInTheLanguageOfTheEnvironment() throws {
        let title = LocalizedStringResource("Copy Code", bundle: .atURL(Bundle.module.bundleURL))
        let host = HostedView(
            MarkdownView("Hello world")
                .markdownEditMenu { _ in MarkdownMenuButton(title) {} }
                .environment(\.locale, Locale(identifier: "de")),
        )
        let items = try #require(host.textView).menuItems(for: NSRange(location: 0, length: 5))
        #expect(items.contains { $0.title == "Code kopieren" })
    }
}

/// An item of the menu on all platforms.
struct TestMenuItem {
    let title: String
    let choose: @MainActor () -> Void
}

extension MarkdownTextView {
    // MARK: - Private Properties
    /// A Markdown view inside of a custom block.
    fileprivate var nestedTextView: MarkdownTextView? {
        func find(in view: PlatformView) -> MarkdownTextView? {
            view.subviews.lazy.compactMap { $0 as? MarkdownTextView ?? find(in: $0) }.first
        }
        return find(in: self)
    }

    // MARK: - Methods
    /// Selects a text and returns the first level of the menu for it, without separators.
    fileprivate func menuItems(for range: NSRange) -> [TestMenuItem] {
        #if canImport(UIKit)
        prepareForTouches()
        let menu = selectionView?.editMenu(for: UIKitTextRange(range), suggestedActions: [])
        return menu?.actions.map { action in
            TestMenuItem(title: action.title) { action.performWithSender(nil, target: nil) }
        } ?? []
        #else
        selectedRange = range
        guard let menu = menuForSelection() else { return [] }
        return menu.items.filter { !$0.isSeparatorItem }.map { item in
            TestMenuItem(title: item.title) { menu.performActionForItem(at: menu.index(of: item)) }
        }
        #endif
    }
}

#if canImport(UIKit)
extension UIMenu {
    /// The actions of the menu and of the groups in it, but not those of submenus.
    var actions: [UIAction] {
        children.flatMap { element -> [UIAction] in
            if let menu = element as? UIMenu { return menu.options.contains(.displayInline) ? menu.actions : [] }
            return (element as? UIAction).map { [$0] } ?? []
        }
    }
}
#endif
#endif
