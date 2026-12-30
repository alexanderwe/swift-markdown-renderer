#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The menu for selected text, and what apps can change about it.
@MainActor
struct AppKitMenuTests {
    private final class MenuDelegate: MarkdownTextViewDelegate {
        // MARK: - Public Properties
        var change: (NSMenu) -> NSMenu? = { $0 }
        private(set) var titles: [String] = []
        private(set) var indexes: [Int] = []

        // MARK: - Methods
        func markdownTextView(_: MarkdownTextView, menu: NSMenu, for _: NSEvent, at characterIndex: Int) -> NSMenu? {
            titles = menu.items.map(\.title)
            indexes.append(characterIndex)
            return change(menu)
        }
    }

    // MARK: - Private Properties
    private let stage = TestStage("See [the docs](https://example.com) or this\n\nLast paragraph")
    private let delegate = MenuDelegate()

    // MARK: - Initializers
    init() {
        stage.view.pasteboard = .withUniqueName()
        stage.view.delegate = delegate
    }

    // MARK: - Methods
    private func menu(at text: String) throws -> NSMenu? {
        try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: text)))
    }

    // MARK: Delegate
    @Test("The delegate gets the finished menu and the character under the pointer")
    func theDelegateGetsTheFinishedMenu() throws {
        let menu = try #require(try menu(at: "docs"))
        #expect(delegate.titles.prefix(5) == ["Open Link", "Copy Link", "", "Look Up “docs”", ""])
        #expect(delegate.titles.contains("Copy") && menu.items.map(\.title) == delegate.titles)
        #expect(delegate.indexes == [stage.range(of: "docs").location])
    }

    @Test("The delegate can add, remove and replace items")
    func theDelegateCanChangeTheMenu() throws {
        delegate.change = { menu in
            menu.removeItem(at: menu.items.count - 1)
            menu.insertItem(NSMenuItem(title: "Quote", action: nil, keyEquivalent: ""), at: 0)
            return menu
        }
        let changed = try #require(try menu(at: "this"))
        #expect(changed.items.first?.title == "Quote" && changed.items.count == delegate.titles.count)
        let other = NSMenu()
        other.addItem(withTitle: "Other", action: nil, keyEquivalent: "")
        delegate.change = { _ in other }
        #expect(try menu(at: "this") === other)
        delegate.change = { _ in nil }
        #expect(try menu(at: "this") == nil)
    }

    @Test("A menu of the view replaces everything, also what the delegate wants")
    func aMenuOfTheView() throws {
        let own = NSMenu()
        stage.view.menu = own
        #expect(try menu(at: "this") === own && delegate.indexes.isEmpty)
    }

    @Test("Without a selection, the delegate is still asked about links and can add items to an empty menu")
    func textThatCannotBeSelected() throws {
        stage.view.isSelectable = false
        #expect(try menu(at: "docs")?.items.map(\.title) == ["Open Link", "Copy Link"])
        #expect(try menu(at: "Last") == nil && delegate.indexes.count == 2)
        delegate.change = { menu in
            menu.addItem(withTitle: "New", action: nil, keyEquivalent: "")
            return menu
        }
        #expect(try menu(at: "Last")?.items.map(\.title) == ["New"])
    }

    @Test("The item for copying can be found by its action, and copies")
    func theItemForCopying() throws {
        let menu = try #require(try menu(at: "this"))
        let index = menu.indexOfItem(withTarget: stage.view, andAction: #selector(MarkdownTextView.copy(_:)))
        #expect(try #require(menu.item(at: index)).title == "Copy")
        menu.performActionForItem(at: index)
        #expect(stage.view.pasteboard.string(forType: .string) == "this")
    }

    // MARK: SwiftUI
    @Test("The items of the modifier are a group after Copy")
    func theItemsOfTheModifier() throws {
        var chosen: [String] = []
        let host = HostedView(MarkdownView("Hello world").markdownEditMenu { selection in
            MarkdownMenuButton("Quote", systemImage: "text.quote") { chosen.append(selection.plainText) }
            MarkdownMenuButton("Unavailable") {}.disabled()
            MarkdownMenu("More") {
                MarkdownMenuButton("Nested", role: .destructive) { chosen.append("nested \(selection.plainText)") }
                MarkdownMenuButton("Also unavailable") {}.disabled()
            }
        })
        let view = try #require(host.textView)
        view.selectedRange = NSRange(location: 6, length: 5)
        let menu = try #require(view.menuForSelection())
        let titles = menu.items.map { $0.isSeparatorItem ? "-" : $0.title }
        #expect(titles.dropLast() == ["Look Up “world”", "-", "Copy", "-", "Quote", "Unavailable", "More", "-"])
        #expect(titles.last?.hasPrefix("Share") == true)
        menu.update()
        #expect(menu.item(withTitle: "Quote")?.isEnabled == true && menu.item(withTitle: "Quote")?.image != nil)
        #expect(menu.item(withTitle: "Unavailable")?.isEnabled == false)
        menu.performActionForItem(at: menu.indexOfItem(withTitle: "Quote"))
        let submenu = try #require(menu.item(withTitle: "More")?.submenu)
        submenu.update()
        #expect(submenu.items.map(\.isEnabled) == [true, false])
        submenu.performActionForItem(at: 0)
        #expect(chosen == ["world", "nested world"])
    }

    // MARK: Commands of the system
    private func titles(of menu: NSMenu?) -> [String]? {
        menu?.items.map { $0.isSeparatorItem ? "-" : $0.title.hasPrefix("Share") ? "Share" : $0.title }
    }

    @Test("Commands of the system can be removed, without leaving separators behind", arguments: [
        ([], ["Look Up “this”", "-", "Copy", "-", "Share"]),
        (.lookUp, ["Copy", "-", "Share"]),
        (.copy, ["Look Up “this”", "-", "Share"]),
        ([.share, .selectAll], ["Look Up “this”", "-", "Copy"]),
        ([.lookUp, .share], ["Copy"]),
    ] as [(MarkdownSystemCommands, [String])])
    func removedCommands(commands: MarkdownSystemCommands, expected: [String]) throws {
        stage.view.removedMenuCommands = commands
        let menu = try menu(at: "this")
        #expect(titles(of: menu) == expected)
        #expect(delegate.titles.count == expected.count)
    }

    @Test("Without any command, there is no menu, but links keep theirs")
    func allCommandsAreRemoved() throws {
        stage.view.removedMenuCommands = [.copy, .selectAll, .lookUp, .share]
        #expect(try menu(at: "this") == nil)
        #expect(try titles(of: menu(at: "docs")) == ["Open Link", "Copy Link"])
        stage.view.delegate = nil
        #expect(try menu(at: "this") == nil)
    }

    @Test("AppKit only adds the Writing Tools if they are not removed")
    func writingTools() throws {
        #expect(try menu(at: "this")?.automaticallyInsertsWritingToolsItems == true)
        stage.view.removedMenuCommands = .writingTools
        let menu = try #require(try menu(at: "this"))
        #expect(!menu.automaticallyInsertsWritingToolsItems)
        #expect(titles(of: menu) == ["Look Up “this”", "-", "Copy", "-", "Share"])
    }

    @Test("Text can still be copied if the command is not in the menu")
    func copyingWithoutTheCommand() throws {
        stage.view.removedMenuCommands = .copy
        _ = try menu(at: "this")
        let item = NSMenuItem(title: "Copy", action: #selector(MarkdownTextView.copy(_:)), keyEquivalent: "c")
        #expect(stage.view.validateMenuItem(item))
        stage.view.copy(nil)
        #expect(stage.view.pasteboard.string(forType: .string) == "this")
    }

    @Test("The items of the modifier keep their place if commands of the system are removed", arguments: [
        (.copy, ["Look Up “Hello”", "-", "Quote", "-", "Share"]),
        ([.copy, .lookUp], ["Quote", "-", "Share"]),
        ([.copy, .share], ["Look Up “Hello”", "-", "Quote"]),
        ([.copy, .lookUp, .share], ["Quote"]),
    ] as [(MarkdownSystemCommands, [String])])
    func theItemsOfTheModifierStay(commands: MarkdownSystemCommands, expected: [String]) throws {
        let host = HostedView(
            MarkdownView("Hello world")
                .markdownEditMenu { _ in MarkdownMenuButton("Quote") {} }
                .markdownEditMenu(removing: commands),
        )
        let view = try #require(host.textView)
        view.selectedRange = NSRange(location: 0, length: 5)
        #expect(titles(of: view.menuForSelection()) == expected)
    }

    // MARK: Keyboard and VoiceOver
    @Test("With the keyboard, the menu belongs to the selection, also if it has several lines")
    func theMenuForTheKeyboard() {
        #expect(stage.view.selectionAnchorRect == .null)
        for range in [stage.range(of: "docs"), NSRange(location: 8, length: stage.view.document.text.utf16.count - 8)] {
            stage.view.selectedRange = range
            #expect(stage.view.bounds.contains(stage.view.selectionAnchorRect))
            _ = stage.view.menuForSelection()
            #expect(stage.view.selectedRange == range)
        }
    }

    @Test("A selection outside of the visible area has no place for a menu")
    func aSelectionThatIsNotVisible() {
        let stage = TestStage((1 ... 100).map { "Paragraph \($0)" }.joined(separator: "\n\n"))
        stage.view.selectedRange = stage.range(of: "Paragraph 1\n")
        #expect(!stage.view.selectionAnchorRect.isEmpty)
        stage.scroll(to: 1000)
        stage.settle()
        #expect(stage.view.selectionAnchorRect == .null)
    }

    @Test("VoiceOver opens the menu for a paragraph, or for the part of it that is selected")
    func voiceOverOpensTheMenu() {
        let view = stage.view
        // Without a menu, nothing appears on the screen and waits for a click.
        delegate.change = { _ in nil }
        let elements = view.blockAccessibilityElements.compactMap { $0 as? UnitAccessibilityElement }
        func showMenu(for element: UnitAccessibilityElement) -> Bool {
            let result = element.accessibilityPerformShowMenu()
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
            return result
        }
        #expect(showMenu(for: elements[1]) && delegate.titles.contains("Look Up “Last paragraph”"))
        view.selectedRange = stage.range(of: "Last")
        #expect(showMenu(for: elements[1]) && delegate.titles.contains("Look Up “Last”"))
        #expect(view.selectedRange == stage.range(of: "Last"))
        #expect(showMenu(for: elements[0]) && delegate.titles.contains("Look Up “See the docs or this”"))
        #expect(delegate.indexes.count == 3)
        view.isSelectable = false
        #expect(!showMenu(for: elements[0]) && delegate.indexes.count == 3)
    }
}

extension MarkdownTextView {
    /// The menu that AppKit shows if somebody uses the keyboard.
    func menuForSelection() -> NSMenu? {
        let anchor = selectionAnchorRect
        return NSEvent.mouseEvent(
            with: .rightMouseDown,
            location: convert(CGPoint(x: anchor.midX, y: anchor.midY), to: nil),
            modifierFlags: [],
            timestamp: 0,
            windowNumber: window?.windowNumber ?? 0,
            context: nil,
            eventNumber: 0,
            clickCount: 1,
            pressure: 1,
        ).flatMap(menu)
    }
}
#endif
