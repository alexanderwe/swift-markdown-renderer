import DeveloperToolsSupport
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The items that an app creates for the menu, without the menu itself.
@MainActor
struct MarkdownMenuTests {
    /// The titles of all items. Those of a submenu follow in brackets.
    private func outline(@MarkdownMenuBuilder _ content: () -> MarkdownMenuContent) -> [String] {
        outline(content().items)
    }

    private func outline(_ items: [MarkdownMenuContent.Item]) -> [String] {
        items.map { item in
            let title = item.title.string(in: .current)
            return switch item.kind {
            case .button: title
            case let .toggle(isOn): "\(title) \(isOn.wrappedValue ? "on" : "off")"
            case let .menu(items), let .section(items): "\(title) [\(outline(items).joined(separator: ", "))]"
            case .share: "Share \(title)"
            case let .linkCommands(link, _): "Link \(link.destination)"
            }
        }
    }

    @Test("Conditions, loops, submenus and functions can be combined", arguments: [true, false])
    func everythingCanBeCombined(condition: Bool) {
        @MarkdownMenuBuilder
        func more() -> MarkdownMenuContent {
            MarkdownMenuButton("Function 1") {}
            MarkdownMenuButton("Function 2") {}
        }
        let result = outline {
            MarkdownMenuButton("First", systemImage: "1.circle") {}
            if condition { MarkdownMenuButton("Optional") {} }
            if condition {
                MarkdownMenuButton("If", role: .destructive) {}
            } else {
                MarkdownMenuButton("Else") {}
            }
            MarkdownMenu("Menu", systemImage: "folder") {
                for number in 1 ... 3 { MarkdownMenuButton("Number \(number)") {} }
                MarkdownMenu("Nested") { MarkdownMenuButton("Deep") {} }
            }
            more()
            if #available(iOS 9999, macOS 9999, tvOS 9999, watchOS 9999, visionOS 9999, *) { MarkdownMenuButton("Future") {} }
        }
        #expect(result == ["First"] + (condition ? ["Optional", "If"] : ["Else"])
            + ["Menu [Number 1, Number 2, Number 3, Nested [Deep]]", "Function 1", "Function 2"])
    }

    @Test("Toggles, sections, sharing and the commands for a link are in the order in which they are written")
    func otherItems() throws {
        let url = try #require(URL(string: "https://a.com"))
        let link = MarkdownLink(destination: "https://b.com", title: nil, content: [])
        let result = outline {
            MarkdownMenuToggle("Bookmark", systemImage: "bookmark", isOn: .constant(true))
            MarkdownMenuSection("Group") {
                MarkdownMenuShareLink(item: url)
                MarkdownMenuShareLink("Text", item: "Text")
            }
            MarkdownMenuSection { MarkdownLinkCommands(for: link) }
            MarkdownMenuToggle(String("Off"), isOn: .constant(false)).disabled()
        }
        #expect(result == ["Bookmark on", "Group [Share , Share Text]", " [Link https://b.com]", "Off off"])
    }

    @Test("A menu can be empty, and an empty submenu is not shown")
    func emptyMenus() {
        #expect(outline {}.isEmpty)
        #expect(outline { MarkdownMenuSection("Empty") { MarkdownMenuSection {} } }.isEmpty)
        #expect(outline { MarkdownMenu("Empty") { MarkdownMenu("Also empty") {} } }.isEmpty)
    }

    @Test("Literals are localized, but not other strings")
    func titlesAreLocalized() {
        let key = "Copy Code"
        let resource = LocalizedStringResource("Copy Code", bundle: .atURL(Bundle.module.bundleURL))
        let german = Locale(identifier: "de")
        func title(_ button: MarkdownMenuButton) -> String { button.item.title.string(in: german) }
        #expect(title(MarkdownMenuButton(resource) {}) == "Code kopieren")
        #expect(title(MarkdownMenuButton(key) {}) == "Copy Code")
        #expect(title(MarkdownMenuButton(key.dropLast(5)) {}) == "Copy")
        let literal = MarkdownMenuButton("Literal") {}
        guard case .localized = literal.item.title else {
            Issue.record("A literal should be looked up in the app")
            return
        }
    }

    @Test("A disabled button cannot be enabled again")
    func disabledButtons() {
        let button = MarkdownMenuButton("Button") {}
        #expect(!button.item.isDisabled && button.disabled().item.isDisabled)
        #expect(!button.disabled(false).item.isDisabled && button.disabled(true).disabled(false).item.isDisabled)
    }

    @Test("The text of a selection is what would be copied")
    func theTextOfASelection() {
        let document = MarkdownDocument(parsing: "- One\n- **Two**")
        let everything = NSRange(location: 0, length: document.text.utf16.count)
        #expect(MarkdownTextSelection(document: document, range: everything).plainText == "- One\n- Two")
        let word = (document.text as NSString).range(of: "Two")
        #expect(MarkdownTextSelection(document: document, range: word).plainText == "Two")
    }

    @Test("The Markdown of a selection can be found as the documentation shows it")
    func theMarkdownOfASelection() {
        let document = MarkdownDocument(parsing: "Söme **bold** and `code`")
        let range = NSRange(location: 5, length: document.text.utf16.count - 6)
        let selection = MarkdownTextSelection(document: document, range: range)
        let source = selection.document.source.utf8
        let sourceRange = selection.document.sourceRange(forTextRange: selection.range)
        let start = source.index(source.startIndex, offsetBy: sourceRange.lowerBound)
        let end = source.index(source.startIndex, offsetBy: sourceRange.upperBound)
        #expect(selection.document.source[start ..< end] == "bold** and `cod")
    }
}
