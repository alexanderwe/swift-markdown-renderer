#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// Links, menus and everything that uses the selected text.
@MainActor
struct AppKitCommandTests {
    // MARK: - Private Properties
    private let source = """
    See [the docs](https://example.com/docs) or [here](page.html#part).

    - First ![A cat](cat.png)
    - Second $x^2$
    """

    // MARK: - Methods
    private func stage(_ source: String? = nil) -> TestStage {
        let stage = TestStage(source ?? self.source)
        // The user's clipboard is not for tests.
        stage.view.pasteboard = .withUniqueName()
        return stage
    }

    // MARK: Links
    @Test("A click opens a link, but a drag selects its text")
    func aClickOpensALink() throws {
        let stage = stage()
        let delegate = TestDelegate()
        var opened: [URL] = []
        stage.view.delegate = delegate
        stage.view.openURL = { opened.append($0) }
        let url = try #require(URL(string: "https://example.com/docs"))
        try stage.click(at: stage.point(at: "docs"))
        #expect(delegate.urls == [url] && opened == [url] && stage.view.selectedRange == nil)
        try stage.drag(from: stage.point(at: "docs"), to: [stage.point(at: "cs")])
        #expect(opened.count == 1)
        try stage.drag(from: stage.start(of: "the docs"), to: [stage.start(of: "docs"), stage.start(of: "here")])
        #expect(opened.count == 1 && stage.view.selectedRange == stage.range(of: "the docs or "))
        // Two clicks select a word and open nothing.
        try stage.click(at: stage.point(at: "docs"), clicks: 2)
        #expect(opened.count == 1 && stage.view.selectedRange == stage.range(of: "docs"))
        delegate.opensLinks = false
        try stage.click(at: stage.point(at: "docs"))
        #expect(delegate.urls.count == 2 && opened.count == 1)
        stage.view.isSelectable = false
        try stage.click(at: stage.point(at: "docs"))
        #expect(delegate.urls.count == 3)
    }

    @Test("Relative and malformed links are never opened by the system", arguments: [
        "page.html#part", "#part", "<>", "<https://exa mple.com:port/%zz>", "<:::>", "//host", "",
    ])
    func brokenLinksDoNothing(destination: String) throws {
        let stage = stage("Some [link text](\(destination)) here")
        let delegate = TestDelegate()
        var opened: [URL] = []
        stage.view.delegate = delegate
        stage.view.openURL = { opened.append($0) }
        try stage.click(at: stage.point(at: "text"))
        _ = try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: "text")))
        #expect(opened.isEmpty)
        #expect(delegate.urls.allSatisfy { $0.scheme?.isEmpty != false })
    }

    @Test("Other apps can read the structure of copied text")
    func otherAppsCanReadTheStructureOfCopiedText() throws {
        let stage = stage("# Über 👍\n\n- One **two**\n- [Three](https://example.com)\n\n| a | b |\n|---|---|\n| c | d |")
        stage.view.selectAll(nil)
        stage.view.copy(nil)
        #expect(stage.view.pasteboard.pasteboardItems?.count == 1)
        #expect(stage.view.pasteboard.string(forType: .string)?.hasPrefix("Über 👍\n- One two") == true)
        let html = try #require(stage.view.pasteboard.data(forType: .html))
        // This is what the text system does when it pastes.
        let text = try #require(NSAttributedString(html: html, documentAttributes: nil))
        func attributes(of word: String) -> [NSAttributedString.Key: Any] {
            text.attributes(at: (text.string as NSString).range(of: word).location, effectiveRange: nil)
        }
        #expect(text.string.hasPrefix("Über 👍\n"))
        #expect((attributes(of: "two")[.font] as? NSFont)?.fontDescriptor.symbolicTraits.contains(.bold) == true)
        #expect((attributes(of: "One")[.paragraphStyle] as? NSParagraphStyle)?.textLists.count == 1)
        #expect((attributes(of: "d\n")[.paragraphStyle] as? NSParagraphStyle)?.textBlocks.first is NSTextTableBlock)
        #expect((attributes(of: "Three")[.link] as? URL)?.host() == "example.com")
    }

    @Test("Links are only opened if the delegate agrees, wherever they lead", arguments: [
        "https://example.com", "file:///Applications/Calculator.app", "app:page",
    ])
    func linksAreOnlyOpenedIfTheDelegateAgrees(address: String) throws {
        final class SilentDelegate: MarkdownTextViewDelegate {}
        let stage = stage("Some [link text](\(address)) here")
        var opened: [URL] = []
        stage.view.openURL = { opened.append($0) }
        try stage.click(at: stage.point(at: "text"))
        let silentDelegate = SilentDelegate()
        stage.view.delegate = silentDelegate
        try stage.click(at: stage.point(at: "text"))
        #expect(opened.isEmpty)
        let delegate = TestDelegate()
        stage.view.delegate = delegate
        try stage.click(at: stage.point(at: "text"))
        #expect(opened == delegate.urls && opened.count == 1)
    }

    @Test("The mouse pointer and the tooltip show links")
    func thePointerShowsLinks() {
        let stage = stage()
        #expect(stage.view.cursor(at: stage.point(at: "docs")) == .pointingHand)
        #expect(stage.view.cursor(at: stage.point(at: "First")) == .iBeam)
        stage.view.updateToolTips()
        let text = stage.view.view(stage.view, toolTip: 0, at: stage.point(at: "here"), userData: nil)
        #expect(text == "page.html#part")
        #expect(stage.view.responds(to: NSSelectorFromString("view:stringForToolTip:point:userData:")))
    }

    // MARK: Copy
    @Test("Copy writes readable text and does nothing without a selection")
    func copyWritesReadableText() {
        let stage = stage()
        let copy = NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        #expect(!stage.view.validateMenuItem(copy))
        stage.view.copy(nil)
        #expect(stage.view.pasteboard.string(forType: .string) == nil)
        stage.window.makeFirstResponder(stage.view)
        stage.window.firstResponder?.tryToPerform(#selector(NSResponder.selectAll), with: nil)
        #expect(stage.view.validateMenuItem(copy))
        stage.window.firstResponder?.tryToPerform(#selector(NSText.copy(_:)), with: nil)
        #expect(stage.view.pasteboard.string(forType: .string) == "See the docs or here.\n- First A cat\n- Second $x^2$")
    }

    // MARK: Menu
    @Test("The context menu of a link opens and copies it")
    func theContextMenuOfALink() throws {
        let stage = stage()
        let delegate = TestDelegate()
        var opened: [URL] = []
        stage.view.openURL = { opened.append($0) }
        let event = try stage.mouse(.rightMouseDown, at: stage.point(at: "docs"))
        // Without a delegate, links do not open, but can still be copied.
        #expect(stage.view.menu(for: event)?.items.map(\.title).prefix(2) == ["Copy Link", ""])
        stage.view.delegate = delegate
        let menu = try #require(stage.view.menu(for: event))
        let titles = menu.items.map(\.title)
        #expect(titles.prefix(3) == ["Open Link", "Copy Link", ""] && delegate.urls.isEmpty)
        menu.performActionForItem(at: 0)
        #expect(opened.map(\.absoluteString) == ["https://example.com/docs"])
        menu.performActionForItem(at: 1)
        #expect(stage.view.pasteboard.string(forType: .string) == "https://example.com/docs")
        #expect(NSURL(from: stage.view.pasteboard)?.absoluteString == "https://example.com/docs")
        #expect(stage.view.pasteboard.pasteboardItems?.count == 1)
    }

    @Test("The context menu selects the word under the pointer and keeps a selection it is on")
    func theContextMenuSelectsAWord() throws {
        let stage = stage()
        let menu = try #require(try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: "Second"))))
        #expect(stage.view.selectedRange == stage.range(of: "Second"))
        #expect(menu.items.first?.title == "Look Up “Second”")
        let copy = try #require(menu.items.firstIndex { $0.title == "Copy" })
        menu.performActionForItem(at: copy)
        #expect(stage.view.pasteboard.string(forType: .string) == "Second")
        #expect(menu.items.last?.title.hasPrefix("Share") == true)
        stage.view.selectAll(nil)
        _ = try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: "Second")))
        #expect(stage.view.selectedRange?.length == stage.view.document.text.utf16.count)

        stage.view.isSelectable = false
        #expect(try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: "Second"))) == nil)
        let own = NSMenu()
        stage.view.menu = own
        #expect(try stage.view.menu(for: stage.mouse(.rightMouseDown, at: stage.point(at: "docs"))) === own)
    }

    // MARK: Services and dragging
    @Test("Services receive the selected text")
    func servicesReceiveTheSelectedText() throws {
        let stage = stage()
        #expect(stage.view.validRequestor(forSendType: .string, returnType: nil) == nil)
        stage.view.selectedRange = stage.range(of: "First")
        let requestor = try #require(stage.view.validRequestor(forSendType: .string, returnType: nil) as? NSObject)
        #expect(requestor.responds(to: #selector((any NSServicesMenuRequestor).writeSelection(to:types:))))
        #expect(stage.view.writeSelection(to: stage.view.pasteboard, types: [.string]))
        #expect(stage.view.pasteboard.string(forType: .string) == "First")
        // The text cannot be replaced.
        #expect(stage.view.validRequestor(forSendType: .string, returnType: .string) == nil)
    }

    @Test("Dragging takes a picture of the selected text along")
    func draggingTakesAPictureAlong() throws {
        let stage = stage()
        #expect(stage.view.selectedTextDraggingItem() == nil)
        stage.view.selectedRange = stage.range(of: "First")
        let item = try #require(stage.view.selectedTextDraggingItem())
        #expect((item.item as? NSPasteboardItem)?.string(forType: .string) == "First")
        let rect = try #require(stage.view.controller.layout.textRects(for: stage.range(of: "First")).first)
        #expect(item.draggingFrame.contains(CGPoint(x: rect.midX, y: rect.midY)) && item.draggingFrame.width < 60)
    }

    // MARK: Find
    private func findItem(_ action: NSTextFinder.Action, selector: String = "performTextFinderAction:") -> NSMenuItem {
        let item = NSMenuItem(title: "Find", action: NSSelectorFromString(selector), keyEquivalent: "")
        item.tag = action.rawValue
        return item
    }

    @Test("The find bar appears in the scroll view of a single document", arguments: [
        "performTextFinderAction:", "performFindPanelAction:",
    ])
    func theFindBarAppears(selector: String) throws {
        let stage = stage()
        let item = findItem(.showFindInterface, selector: selector)
        let action = try #require(item.action)
        #expect(stage.view.responds(to: action) && stage.view.validateMenuItem(item))
        #expect(!stage.scrollView.isFindBarVisible)
        stage.view.perform(action, with: item)
        #expect(stage.scrollView.isFindBarVisible)
        #expect(!stage.view.validateMenuItem(findItem(.replaceAll, selector: selector)))
        stage.view.performTextFinderAction(findItem(.hideFindInterface))
        #expect(!stage.scrollView.isFindBarVisible)
    }

    @Test("In a chat, the commands for finding go on to the app")
    func inAChatTheAppFinds() {
        let stage = TestStage(source, isScrolling: false)
        #expect(!stage.view.responds(to: #selector(NSResponder.performTextFinderAction(_:))))
        #expect(stage.view.responds(to: #selector(MarkdownTextView.copy(_:))))
        #expect(!stage.view.validateMenuItem(findItem(.showFindInterface)))
    }

    @Test("The find bar can read the text, select a match and scroll to it")
    func theFindBarReadsTheText() throws {
        let source = TestDocuments.long(paragraphs: 3000) + "\n\nThe needle is here"
        let stage = TestStage(source, size: CGSize(width: 320, height: 300), font: .systemFont(ofSize: 13.6))
        #expect(!stage.view.controller.layout.isComplete)
        let client = FindClient(view: stage.view)
        let range = stage.range(of: "needle")
        #expect(client.string == stage.view.document.text && !client.isEditable && client.isSelectable)
        #expect(client.rects(forCharacterRange: range)?.isEmpty == true)
        client.selectedRanges = [NSValue(range: range)]
        client.scrollRangeToVisible(range)
        #expect(stage.view.selectedRange == range && client.firstSelectedRange == range)
        let rect = try #require(client.rects(forCharacterRange: range)?.first).rectValue
        #expect(stage.view.visibleRect.contains(rect))
        let visible = try #require(client.visibleCharacterRanges.first).rangeValue
        #expect(NSIntersectionRange(visible, range) == range && visible.length < 5000)
        var effective = NSRange()
        #expect(client.contentView(at: 5, effectiveCharacterRange: &effective) === stage.view)
        #expect(effective.length == client.string.utf16.count)
    }
}
#endif
