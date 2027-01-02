#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import MarkdownRendererCore
import Testing
import UIKit
@testable import MarkdownRenderer

@MainActor
struct UIKitSelectionTests {
    private func selectionView(_ source: String) throws -> (HostedTextView, UIKitSelectionView) {
        let host = HostedTextView(source)
        host.textView.prepareForTouches()
        return try (host, #require(host.textView.selectionView))
    }

    private func range(_ location: Int, _ length: Int) -> UIKitTextRange {
        UIKitTextRange(NSRange(location: location, length: length))
    }

    // MARK: Changes
    @Test("The delegate hears about every change exactly once")
    func everyChangeIsReportedOnce() throws {
        let (host, selection) = try selectionView("Hello world")
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        selection.selectedTextRange = range(6, 5)
        selection.selectedTextRange = range(6, 5)
        host.textView.selectedRange = nil
        host.textView.selectedRange = nil
        #expect(delegate.selectionChanges == [NSRange(location: 0, length: 5), NSRange(location: 6, length: 5), nil])
    }

    @Test("Selected text stays selected while more arrives, but not in another message")
    func selectedTextStaysSelected() {
        let host = HostedTextView("Hello world")
        let delegate = RecordingDelegate()
        host.textView.selectedRange = NSRange(location: 6, length: 5)
        host.textView.delegate = delegate
        host.textView.document = MarkdownDocument(parsing: "Hello world, how are you?")
        #expect(host.textView.selectedRange == NSRange(location: 6, length: 5) && delegate.selectionChanges.isEmpty)
        host.textView.document = MarkdownDocument(parsing: "Something completely different")
        #expect(host.textView.selectedRange == nil && delegate.selectionChanges == [nil])
    }

    @Test("There is only one selection in a window")
    func thereIsOnlyOneSelectionInAWindow() {
        let host = HostedTextView("First")
        let other = MarkdownTextView(frame: CGRect(x: 0, y: 100, width: 300, height: 100))
        other.document = MarkdownDocument(parsing: "Second")
        host.window.addSubview(other)
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        other.selectedRange = NSRange(location: 0, length: 6)
        #expect(host.textView.selectedRange == nil && other.selectedRange?.length == 6)
        let elsewhere = HostedTextView("Third")
        elsewhere.textView.selectedRange = NSRange(location: 0, length: 5)
        #expect(other.selectedRange?.length == 6)
    }

    @Test("Selecting text shows the handles, but does not take the keyboard away from a text field")
    func selectingTextDoesNotInterruptTyping() async {
        let host = HostedTextView("Hello world")
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        await host.wait { host.textView.isSystemShowingSelection }
        #expect(host.textView.isSystemShowingSelection)

        let field = UITextField(frame: CGRect(x: 0, y: 0, width: 100, height: 40))
        host.window.addSubview(field)
        #expect(field.becomeFirstResponder())
        // Like a tap somewhere else, this ends the selection.
        await host.wait { host.textView.selectedRange == nil }
        #expect(host.textView.selectedRange == nil)
        host.textView.selectedRange = NSRange(location: 6, length: 5)
        try? await Task.sleep(for: .milliseconds(50))
        #expect(field.isFirstResponder && !host.textView.isSystemShowingSelection)
        #expect(host.textView.selectedRange == NSRange(location: 6, length: 5))
    }

    @Test("A selection survives when the view leaves the window for a while")
    func aSelectionSurvivesLeavingTheWindow() async {
        let host = HostedTextView("Hello world")
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        await host.wait { host.textView.isSystemShowingSelection }
        let superview = host.scrollView.superview
        host.scrollView.removeFromSuperview()
        try? await Task.sleep(for: .milliseconds(50))
        #expect(host.textView.selectedRange == NSRange(location: 0, length: 5))
        superview?.addSubview(host.scrollView)
        await host.wait { host.textView.isSystemShowingSelection }
        #expect(host.textView.isSystemShowingSelection)
    }

    @Test("Text that is not selectable has no interactions, but the app can still select it")
    func notSelectable() throws {
        let (host, _) = try selectionView("Hello [world](https://example.com)")
        host.textView.selectedRange = NSRange(location: 0, length: 5)
        host.textView.isSelectable = false
        #expect(host.textView.selectionView == nil && host.textView.subviews.isEmpty)
        #expect(host.textView.selectedRange?.length == 5)
        host.textView.prepareForTouches()
        #expect(host.textView.selectionView == nil && host.textView.linkRecognizer != nil)
    }

    @Test("A click is where a pointer starts to select, but selects nothing itself")
    func aClickSelectsNothing() throws {
        let (host, selection) = try selectionView("Hello world")
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        selection.selectedTextRange = range(3, 0)
        #expect((selection.selectedTextRange as? UIKitTextRange)?.range == NSRange(location: 3, length: 0))
        #expect(host.textView.selectedRange == nil && delegate.selectionChanges.isEmpty)
        selection.selectedTextRange = range(3, 4)
        #expect(host.textView.selectedRange == NSRange(location: 3, length: 4))
        host.textView.selectedRange = nil
        #expect(selection.selectedTextRange == nil)
    }

    // MARK: Positions
    @Test("Copying offers plain and formatted text as a single item")
    func copyingOffersPlainAndFormattedText() throws {
        let (host, selection) = try selectionView("Hello **world**")
        host.textView.selectedRange = NSRange(location: 0, length: 11)
        // Tests of a package are not allowed to read the general one.
        let pasteboard = UIPasteboard.withUniqueName()
        host.textView.pasteboard = pasteboard
        selection.copy(nil)
        #expect(pasteboard.numberOfItems == 1 && pasteboard.string == "Hello world")
        let html = try #require(pasteboard.data(forPasteboardType: "public.html"))
        #expect(String(decoding: html, as: UTF8.self).hasSuffix("<p>Hello <strong>world</strong></p>"))
    }

    @Test("Offsets stay inside of the text")
    func offsetsStayInsideOfTheText() throws {
        let (_, selection) = try selectionView("Hello\n\nworld")
        #expect(selection.offset(from: selection.beginningOfDocument, to: selection.endOfDocument) == 11)
        #expect(selection.position(from: selection.beginningOfDocument, offset: -1) == nil)
        #expect(selection.position(from: selection.endOfDocument, offset: 1) == nil)
        #expect(selection.compare(selection.beginningOfDocument, to: selection.endOfDocument) == .orderedAscending)
        #expect(selection.text(in: range(3, 5)) == "lo\nwo")
        #expect(selection.text(in: range(9, 50)) == "ld")
    }

    @Test("The arrow keys move by whole characters, and to the left in right-to-left text")
    func arrowKeysMoveByWholeCharacters() throws {
        func move(_ direction: UITextLayoutDirection, from offset: Int, in source: String) throws -> Int? {
            let (_, selection) = try selectionView(source)
            let position = selection.position(from: UIKitTextPosition(offset), in: direction, offset: 1)
            return (position as? UIKitTextPosition)?.offset
        }
        #expect(try move(.right, from: 1, in: "a👩‍👩‍👧b") == 9)
        #expect(try move(.left, from: 9, in: "a👩‍👩‍👧b") == 1)
        #expect(try move(.left, from: 0, in: "abc") == 0)
        #expect(try move(.right, from: 3, in: "abc") == 3)
        #expect(try move(.left, from: 0, in: "שלום") == 1)
        #expect(try move(.down, from: 1, in: "One\n\nTwo") == 5)
        #expect(try move(.up, from: 5, in: "One\n\n---\n\nTwo") == 0)
        #expect(try move(.up, from: 1, in: "One") == 0)
        #expect(try move(.down, from: 1, in: "One") == 3)
    }

    @Test("Words, and the characters at a point")
    func wordsAndCharacters() throws {
        let (host, selection) = try selectionView("Hello wide world")
        let word = selection.tokenizer.rangeEnclosingPosition(UIKitTextPosition(7), with: .word, inDirection: .storage(.forward))
        #expect((word as? UIKitTextRange)?.range == NSRange(location: 6, length: 4))
        for offset in 0 ..< 16 {
            let rect = try #require(host.textView.controller.layout.selectionRects(for: NSRange(location: offset, length: 1))
                .first)
            let character = selection.characterRange(at: CGPoint(x: rect.midX + rect.width / 4, y: rect.midY)) as? UIKitTextRange
            #expect(character?.range == NSRange(location: offset, length: 1))
        }
    }

    @Test("The rectangles of a selection know where the handles are")
    func rectanglesKnowWhereTheHandlesAre() throws {
        let (_, selection) = try selectionView("One\n\nTwo\n\nThree")
        let rects = selection.selectionRects(for: range(1, 10))
        #expect(rects.map(\.containsStart) == [true, false, false])
        #expect(rects.map(\.containsEnd) == [false, false, true])
        #expect(selection.selectionRects(for: range(1, 0)).isEmpty)
    }

    @Test("Selecting a very long document only looks at the visible text")
    func selectingAVeryLongDocument() throws {
        let (host, selection) = try selectionView(TestDocuments.long(paragraphs: 3000))
        let layout = host.textView.controller.layout
        selection.selectAll(nil)
        let length = try #require(layout.units.last.map { NSMaxRange($0.segment.textRange) })
        #expect(host.textView.selectedRange == NSRange(location: 0, length: length))
        let rects = selection.selectionRects(for: range(0, length)).map(\.rect)
        #expect(rects.count < 300)
        #expect(rects.first?.minY == layout.units.first?.frame.minY)
        #expect(try #require(rects.last).maxY > layout.size.height - 100)
        #expect(rects.filter { $0.minY < 600 }.count > 10)
    }

    // MARK: Actions
    @Test("Copying uses the text for other apps")
    func copying() throws {
        let (host, selection) = try selectionView("- One\n- Two ![A cat](cat.png)")
        #expect(!selection.canPerformAction(#selector((any UIResponderStandardEditActions).copy(_:)), withSender: nil))
        selection.selectAll(nil)
        #expect(selection.canPerformAction(#selector((any UIResponderStandardEditActions).copy(_:)), withSender: nil))
        #expect(!selection.canPerformAction(#selector((any UIResponderStandardEditActions).selectAll(_:)), withSender: nil))
        #expect(!selection.canPerformAction(#selector((any UIResponderStandardEditActions).paste(_:)), withSender: nil))
        #expect(host.textView.document.plainText(in: selection.controllerRange) == "- One\n- Two A cat")
    }

    @Test("A selection inside of a link offers actions for it")
    func linkActions() throws {
        let host = HostedTextView("Go [to this page](https://example.com) now")
        let layout = host.textView.controller.layout
        let link = try #require(layout.link(containing: NSRange(location: 6, length: 4)))
        // Without a delegate, links do not open, but can still be copied and shared.
        #expect(host.textView.linkActions(for: link).map(\.title) == ["Copy Link", "Share Link…"])
        let delegate = RecordingDelegate()
        host.textView.delegate = delegate
        #expect(host.textView.linkActions(for: link).map(\.title) == ["Open Link", "Copy Link", "Share Link…"])
        #expect(delegate.urls.isEmpty)
        #expect(layout.link(containing: NSRange(location: 0, length: 6)) == nil)
        #expect(layout.link(containing: NSRange(location: 17, length: 3)) == nil)
    }
}

extension UIKitSelectionView {
    fileprivate var controllerRange: NSRange {
        (selectedTextRange as? UIKitTextRange)?.range ?? NSRange(location: 0, length: 0)
    }
}
#endif
