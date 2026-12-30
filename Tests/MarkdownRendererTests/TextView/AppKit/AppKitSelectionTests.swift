#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitSelectionTests {
    // MARK: - Private Properties
    private let source = "First paragraph here.\n\n- An item\n- Another one\n\n```\nlet code = 1\nlet more = 2\n```\n\nThe end."

    // MARK: - Methods

    // MARK: Mouse
    @Test("Dragging selects text across all blocks, also backwards")
    func draggingSelectsAcrossBlocks() throws {
        let stage = TestStage(source)
        try stage.drag(from: stage.start(of: "paragraph"), to: [stage.start(of: "item"), stage.start(of: "more")])
        let expected = NSUnionRange(stage.range(of: "paragraph"), stage.range(of: "let code = 1\nlet "))
        #expect(stage.view.selectedRange == expected)
        try stage.drag(from: stage.start(of: "more"), to: [stage.start(of: "paragraph")])
        #expect(stage.view.selectedRange == expected)
        #expect(stage.window.firstResponder === stage.view)
    }

    @Test("Dragging above or below the text selects up to the beginning or the end")
    func draggingOutsideOfTheText() throws {
        let stage = TestStage(source)
        let length = stage.view.document.text.utf16.count
        let start = stage.start(of: "item")
        try stage.drag(from: start, to: [CGPoint(x: 5, y: stage.view.controller.layout.size.height + 50)])
        #expect(stage.view.selectedRange.map(NSMaxRange) == length)
        try stage.drag(from: start, to: [CGPoint(x: 200, y: -20)])
        #expect(stage.view.selectedRange == NSRange(location: 0, length: stage.range(of: "item").location))
    }

    @Test("A double click selects a word, and dragging adds whole words")
    func doubleClickSelectsWords() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        #expect(stage.view.selectedRange == stage.range(of: "paragraph"))
        try stage.drag(from: stage.point(at: "paragraph"), to: [stage.point(at: "nother")], clicks: 2)
        #expect(stage.view.selectedRange == NSUnionRange(stage.range(of: "paragraph"), stage.range(of: "Another")))
        try stage.drag(from: stage.point(at: "paragraph"), to: [stage.point(at: "irst")], clicks: 2)
        #expect(stage.view.selectedRange == stage.range(of: "First paragraph"))
    }

    @Test("A triple click selects a paragraph or a line of code")
    func tripleClickSelectsParagraphs() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.point(at: "graph"), clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "First paragraph here."))
        try stage.click(at: stage.point(at: "code"), clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "let code = 1"))
        try stage.drag(from: stage.point(at: "item"), to: [stage.point(at: "code")], clicks: 3)
        #expect(stage.view.selectedRange == stage.range(of: "An item\nAnother one\nlet code = 1"))
    }

    @Test("A click removes the selection, and a Shift-click extends it")
    func shiftClickExtendsTheSelection() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.start(of: "paragraph"))
        #expect(stage.view.selectedRange == nil)
        try stage.click(at: stage.start(of: "item"), flags: .shift)
        #expect(stage.view.selectedRange == stage.range(of: "paragraph here.\nAn "))
        // The other end stays where the first click was.
        try stage.click(at: stage.start(of: "First"), flags: .shift)
        #expect(stage.view.selectedRange == stage.range(of: "First "))
        // After selecting words, whole words are added.
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        try stage.click(at: stage.point(at: "nother"), flags: .shift)
        #expect(stage.view.selectedRange == stage.range(of: "paragraph here.\nAn item\nAnother"))
        try stage.click(at: stage.start(of: "First"))
        #expect(stage.view.selectedRange == nil)
    }

    @Test("A click on the selection only removes it when the button is released")
    func clickOnTheSelection() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        try stage.send(stage.mouse(.leftMouseDown, at: stage.point(at: "graph")))
        #expect(stage.view.selectedRange == stage.range(of: "paragraph"))
        try stage.send(stage.mouse(.leftMouseUp, at: stage.point(at: "graph")))
        #expect(stage.view.selectedRange == nil)
        // Moving the mouse at once starts another selection instead of dragging the text.
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        try stage.drag(from: stage.start(of: "graph"), to: [stage.start(of: "here")])
        #expect(stage.view.selectedRange == stage.range(of: "graph "))
    }

    @Test("Dragging outside of the visible area scrolls")
    func draggingScrolls() async throws {
        let stage = TestStage(TestDocuments.long(paragraphs: 60), size: CGSize(width: 320, height: 200))
        try await stage.settleCompletely()
        try stage.send(stage.mouse(.leftMouseDown, at: CGPoint(x: 10, y: 100)))
        try stage.send(stage.mouse(.leftMouseDragged, at: CGPoint(x: 10, y: 230)))
        let position = stage.scrollView.contentView.bounds.minY
        let selected = try #require(stage.view.selectedRange)
        #expect(position > 0 && stage.view.autoscrollTimer != nil)
        // It continues although the mouse does not move anymore.
        stage.view.autoscrollTimer?.fire()
        stage.view.autoscrollTimer?.fire()
        #expect(stage.scrollView.contentView.bounds.minY > position)
        #expect(try #require(stage.view.selectedRange).length > selected.length)
        try stage.send(stage.mouse(.leftMouseUp, at: CGPoint(x: 10, y: 300)))
        #expect(stage.view.autoscrollTimer == nil)
    }

    @Test("Right-to-left and mixed text is selected in reading order")
    func rightToLeftTextIsSelected() throws {
        let stage = TestStage("هذه فقرة قصيرة\n\nMixed שלום עולם text")
        try stage.click(at: stage.point(at: "قرة"), clicks: 2)
        #expect(stage.view.selectedRange == stage.range(of: "فقرة"))
        // In Arabic, the end of the line is on the left.
        try stage.drag(from: CGPoint(x: 319, y: 8), to: [CGPoint(x: 1, y: 8)])
        #expect(stage.view.selectedRange == stage.range(of: "هذه فقرة قصيرة"))
        try stage.click(at: stage.point(at: "ולם"), clicks: 2)
        #expect(stage.view.selectedRange == stage.range(of: "עולם"))
    }

    // MARK: Keyboard
    @Test("Shift and the arrow keys extend the selection")
    func arrowKeysExtendTheSelection() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.start(of: "paragraph"))
        try stage.press(.right, .shift)
        try stage.press(.right, .shift)
        #expect(stage.view.selectedRange == stage.range(of: "pa"))
        try stage.press(.left, .shift)
        #expect(stage.view.selectedRange == stage.range(of: "p"))
        try stage.press(.right, [.shift, .option])
        #expect(stage.view.selectedRange == stage.range(of: "paragraph"))
        try stage.press(.right, [.shift, .command])
        #expect(stage.view.selectedRange == stage.range(of: "paragraph here."))
        try stage.press(.downArrow, .shift)
        #expect(stage.view.selectedRange == stage.range(of: "paragraph here.\nAn item"))
        try stage.press(.downArrow, [.shift, .command])
        #expect(stage.view.selectedRange.map(NSMaxRange) == stage.view.document.text.utf16.count)
        try stage.press(.escape)
        #expect(stage.view.selectedRange == nil)
    }

    @Test("Vertical movements return to their column after a short line")
    func verticalMovementsKeepTheirColumn() throws {
        let stage = TestStage("A long line of text\n\nShort\n\nAnother long line")
        try stage.click(at: stage.start(of: "of text"))
        let start = stage.range(of: "of text").location
        try stage.press(.downArrow, .shift)
        #expect(stage.view.selectedRange == NSRange(location: start, length: stage.range(of: "\nAnother").location - start))
        try stage.press(.downArrow, .shift)
        let end = try #require(stage.view.selectedRange.map(NSMaxRange))
        let caret = stage.view.controller.layout.caretRect(at: end)
        #expect(abs(caret.minX - stage.start(of: "of text").x) < 6)
        try stage.press(.upArrow, .shift)
        try stage.press(.upArrow, .shift)
        #expect(stage.view.selectedRange == nil)
    }

    @Test("Unused keys are left to the views around")
    func unusedKeysAreLeftToOtherViews() throws {
        final class KeyView: NSView {
            // MARK: - Public Properties
            var characters: [String] = []

            // MARK: - Methods
            override func keyDown(with event: NSEvent) { characters.append(event.characters ?? "") }
        }
        let stage = TestStage(source, isScrolling: false)
        let container = KeyView(frame: stage.view.frame)
        stage.window.contentView = container
        container.addSubview(stage.view)
        stage.window.makeFirstResponder(stage.view)
        try stage.press(TestKey(characters: "a", code: 0))
        try stage.press(.downArrow)
        try stage.press(.escape)
        try stage.press(.right, .shift)
        #expect(container.characters.count == 4)
        stage.view.selectAll(nil)
        try stage.press(.escape)
        #expect(container.characters.count == 4)
    }

    // MARK: State
    @Test("The delegate is called once per change")
    func theDelegateIsCalledOncePerChange() throws {
        let stage = TestStage(source)
        let delegate = TestDelegate()
        stage.view.delegate = delegate
        stage.view.selectedRange = NSRange(location: 0, length: 5)
        stage.view.selectedRange = NSRange(location: 0, length: 5)
        #expect(delegate.selections == [NSRange(location: 0, length: 5)])
        try stage.click(at: stage.point(at: "item"), clicks: 2)
        try stage.click(at: stage.point(at: "code"))
        #expect(delegate.selections == [NSRange(location: 0, length: 5), stage.range(of: "item"), nil])
        stage.view.selectAll(nil)
        stage.view.document = MarkdownDocument(parsing: "First")
        stage.view.selectedRange = nil
        #expect(delegate.selections.count == 6 && delegate.selections[4] == NSRange(location: 0, length: 5))
    }

    @Test("Streaming keeps the selection, and the user can extend it afterwards")
    func streamingKeepsTheSelection() throws {
        let stage = TestStage("Some text that is")
        try stage.drag(from: stage.start(of: "text"), to: [stage.start(of: "that")])
        stage.view.setDocument(MarkdownDocument(parsing: "Some text that is still\n\narriving."), animated: true)
        stage.settle()
        #expect(stage.view.selectedRange == stage.range(of: "text "))
        try stage.press(.right, [.shift, .option])
        #expect(stage.view.selectedRange == stage.range(of: "text that"))
        // A shorter document forgets the ends of the selection that do not exist anymore.
        stage.view.document = MarkdownDocument(parsing: "Some")
        stage.settle()
        #expect(stage.view.selectedRange == nil)
        try stage.press(.left, .shift)
        #expect(stage.view.selectedRange == nil)
    }

    @Test("Selecting text removes the selection of other views in the same window")
    func onlyOneViewPerWindowHasASelection() throws {
        let stage = TestStage(source, isScrolling: false)
        let other = MarkdownTextView(frame: stage.view.frame)
        other.document = MarkdownDocument(parsing: "Another message")
        stage.window.contentView?.addSubview(other, positioned: .below, relativeTo: stage.view)
        let distant = TestStage("Another window")
        other.selectAll(nil)
        distant.view.selectAll(nil)
        #expect(other.selectedRange != nil)
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        #expect(other.selectedRange == nil && stage.view.selectedRange != nil && distant.view.selectedRange != nil)
        // The same applies to a selection by the app.
        other.selectedRange = NSRange(location: 0, length: 3)
        #expect(stage.view.selectedRange == nil && distant.view.selectedRange != nil)
    }

    @Test("Views without a window do not remove the selection of each other")
    func viewsWithoutAWindowKeepTheirSelection() {
        let views = ["First", "Second"].map { source in
            let view = MarkdownTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 100))
            view.document = MarkdownDocument(parsing: source)
            view.selectedRange = NSRange(location: 0, length: 3)
            return view
        }
        #expect(views.allSatisfy { $0.selectedRange != nil })
    }

    @Test("A programmatic selection is visible at once and leaves the focus where it is")
    func programmaticSelectionIsVisible() throws {
        let stage = TestStage(source, size: CGSize(width: 320, height: 200))
        let field = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        stage.window.contentView?.addSubview(field)
        stage.window.makeFirstResponder(field)
        let responder = stage.window.firstResponder
        let before = stage.image()
        stage.view.selectedRange = stage.range(of: "First paragraph")
        #expect(stage.window.firstResponder === responder)
        let path = try #require(stage.view.layers.selectionPath)
        #expect(path.boundingBox.width > 60 && path.boundingBox.minY < 5)
        #expect(stage.image().pixels != before.pixels)
        stage.view.selectedRange = nil
        #expect(stage.view.layers.selectionPath == nil)
    }

    @Test("The highlight shows whether the view has the focus")
    func theHighlightShowsTheFocus() async {
        let stage = TestStage(source)
        stage.window.appearance = NSAppearance(named: .aqua)
        stage.view.selectedRange = NSRange(location: 0, length: 10)
        func color(_ color: NSColor) -> CGColor? {
            var result: CGColor?
            stage.window.effectiveAppearance.performAsCurrentDrawingAppearance { result = color.cgColor }
            return result
        }
        #expect(stage.view.layers.selectionColor == color(.unemphasizedSelectedTextBackgroundColor))
        stage.window.makeFirstResponder(stage.view)
        await Task { @MainActor in }.value
        #expect(stage.view.layers.selectionColor == color(.selectedTextBackgroundColor))
        stage.window.isActive = false
        NotificationCenter.default.post(name: NSWindow.didResignKeyNotification, object: stage.window)
        #expect(stage.view.layers.selectionColor == color(.unemphasizedSelectedTextBackgroundColor))
    }

    @Test("Nothing can be selected if the view does not allow it")
    func isSelectableTurnsOffSelection() throws {
        let stage = TestStage(source)
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        stage.view.isSelectable = false
        #expect(stage.view.selectedRange == nil && stage.window.firstResponder !== stage.view)
        try stage.click(at: stage.point(at: "graph"), clicks: 2)
        stage.view.selectAll(nil)
        #expect(stage.view.selectedRange == nil && stage.window.firstResponder !== stage.view)
        #expect(stage.view.cursor(at: stage.point(at: "graph")) == .arrow)
        #expect(!stage.view.validateMenuItem(NSMenuItem(title: "", action: #selector(NSResponder.selectAll), keyEquivalent: "")))
        // The app still can.
        stage.view.selectedRange = NSRange(location: 0, length: 5)
        #expect(stage.view.selectedRange == NSRange(location: 0, length: 5))
    }
}

@MainActor
final class TestDelegate: MarkdownTextViewDelegate {
    // MARK: - Public Properties
    var selections: [NSRange?] = []
    var urls: [URL] = []
    var opensLinks = true

    // MARK: - Methods
    func markdownTextView(_: MarkdownTextView, shouldOpen url: URL) -> Bool {
        urls.append(url)
        return opensLinks
    }

    func markdownTextViewDidChangeSelection(_ textView: MarkdownTextView) {
        selections.append(textView.selectedRange)
    }
}
#endif
