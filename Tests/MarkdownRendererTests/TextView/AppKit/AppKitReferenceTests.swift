#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// Compares the view with a system text view that shows the same text.
@MainActor
struct AppKitReferenceTests {
    // MARK: - Public Properties
    nonisolated static let texts = [
        "The quick brown fox (it's fast) jumps over the lazy dog, and then it sleeps for a very long time in the warm sun.",
        "First one\n\nSecond paragraph, which is long enough to need more than a single line in this view.\n\nThird",
        "هذه فقرة طويلة باللغة العربية تحتوي على كلمات كثيرة في منتصف النص.\n\nفقرة ثانية قصيرة",
    ]

    // MARK: - Private Properties
    private static let verticalCommands = [
        #selector(NSResponder.moveUpAndModifySelection), #selector(NSResponder.moveDownAndModifySelection),
    ]
    private static let otherCommands = [
        #selector(NSResponder.moveLeftAndModifySelection), #selector(NSResponder.moveRightAndModifySelection),
        #selector(NSResponder.moveWordLeftAndModifySelection), #selector(NSResponder.moveWordRightAndModifySelection),
        #selector(NSResponder.moveToLeftEndOfLineAndModifySelection),
        #selector(NSResponder.moveToRightEndOfLineAndModifySelection),
        #selector(NSResponder.moveToBeginningOfLineAndModifySelection),
        #selector(NSResponder.moveToEndOfLineAndModifySelection),
        #selector(NSResponder.moveParagraphBackwardAndModifySelection),
        #selector(NSResponder.moveParagraphForwardAndModifySelection),
        #selector(NSResponder.moveToBeginningOfDocumentAndModifySelection),
        #selector(NSResponder.moveToEndOfDocumentAndModifySelection),
    ]

    // MARK: - Methods
    @Test("The keyboard selects the same text as in a system text view", arguments: texts)
    func theKeyboardSelectsTheSameText(source: String) {
        let view = TestStage(source, size: CGSize(width: 260, height: 200), isScrolling: false).view
        let reference = reference(for: view)
        // After a vertical movement, the system view forgets the column and which end of a wrapped line was meant.
        let sequences = Self.verticalCommands.map { [$0] } + Self.otherCommands.map { [$0] }
            + Self.otherCommands.flatMap { first in Self.otherCommands.map { [first, $0] } }
        // None of these offsets is at the beginning of a wrapped line, which the system view treats as the end of the previous.
        for start in stride(from: 0, to: view.document.text.utf16.count, by: 11) {
            for sequence in sequences {
                view.select(TextSelection(NSRange(location: start, length: 0)), byUser: true)
                reference.setSelectedRange(NSRange(location: start, length: 0))
                for command in sequence {
                    view.doCommand(by: command)
                    reference.doCommand(by: command)
                }
                #expect(view.userSelection?.range == reference.selectedRange(), "\(start): \(sequence)")
            }
        }
    }

    @Test("Words are the same as in a system text view", arguments: texts)
    func wordsAreTheSame(source: String) {
        let view = TestStage(source, isScrolling: false).view
        let reference = reference(for: view)
        let text = reference.string as NSString
        for index in 0 ..< text.length where text.character(at: index) != 0x0A {
            let position = NSRange(location: index, length: 0)
            #expect(view.navigator.word(at: index)
                == reference.selectionRange(forProposedRange: position, granularity: .selectByWord))
        }
    }

    @Test("Text looks exactly like in a system text view")
    func textLooksLikeInASystemTextView() {
        let stage = TestStage(Self.texts[0], size: CGSize(width: 260, height: 60), isScrolling: false)
        let image = stage.image(background: .white)
        let reference = reference(for: stage.view)
        stage.view.isHidden = true
        let expected = stage.image(background: .white)
        #expect(!reference.isHidden && image.bounds { red, _, _, _ in red < 100 }.width > 200)
        #expect(image.pixels == expected.pixels)
    }

    private func reference(for view: MarkdownTextView) -> NSTextView {
        let textView = NSTextView(usingTextLayoutManager: true)
        textView.frame = view.frame
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.isVerticallyResizable = false
        textView.drawsBackground = false
        let isRightToLeft = view.controller.layout.units[0].key.identity.isRightToLeft
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = isRightToLeft ? .rightToLeft : .leftToRight
        style.alignment = isRightToLeft ? .right : .left
        textView.textStorage?.setAttributedString(NSAttributedString(string: view.document.text, attributes: [
            .font: view.controller.style.bodyFont.platformFont,
            .paragraphStyle: style,
            .foregroundColor: NSColor.labelColor,
        ]))
        view.window?.contentView?.addSubview(textView)
        textView.layoutSubtreeIfNeeded()
        return textView
    }
}
#endif
