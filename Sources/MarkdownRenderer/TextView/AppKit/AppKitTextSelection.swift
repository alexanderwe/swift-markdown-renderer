#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit

/// A selection while the user changes it with the mouse or the keyboard.
struct TextSelection {
    enum Granularity {
        case character
        case word
        case paragraph
    }

    // MARK: - Public Properties
    /// The part that always stays selected: a caret, or the word or paragraph on which the user clicked several times.
    private(set) var anchor: NSRange
    /// The end that moves, or `nil` as long as the user did not choose one of them.
    private(set) var head: TextNavigator.Position?
    private(set) var granularity = Granularity.character

    var range: NSRange {
        guard let head else { return anchor }
        let start = min(anchor.location, head.offset)
        return NSRange(location: start, length: max(NSMaxRange(anchor), head.offset) - start)
    }

    // MARK: - Initializers
    /// Starts with a range whose ends can both be moved.
    init(_ range: NSRange) {
        self.anchor = range
    }

    /// Starts with a click.
    @MainActor
    init(at point: CGPoint, granularity: Granularity, navigator: TextNavigator) {
        self.granularity = granularity
        switch granularity {
        case .character: self.anchor = NSRange(location: navigator.offset(at: point), length: 0)
        case .word: self.anchor = navigator.word(at: navigator.character(at: point))
        case .paragraph: self.anchor = navigator.paragraph(at: navigator.character(at: point))
        }
    }

    // MARK: - Methods
    /// Continues a click or a drag.
    @MainActor
    mutating func extend(to point: CGPoint, navigator: TextNavigator) {
        let offset = navigator.offset(at: point)
        let target: NSRange =
            switch granularity {
            case .character: NSRange(location: offset, length: 0)
            case .word: navigator.word(at: navigator.character(at: point))
            case .paragraph: navigator.paragraph(at: navigator.character(at: point))
            }
        // Outside of the text, everything up to the beginning or the end is selected.
        let isBefore = min(offset, target.location) < anchor.location
        head = TextNavigator.Position(offset: isBefore ? min(offset, target.location) : max(offset, NSMaxRange(target)))
    }

    /// Moves the end of the selection that is closer to a point, unless the user moved the other one before.
    @MainActor
    mutating func extend(byClickingAt point: CGPoint, navigator: TextNavigator) {
        if granularity == .character {
            fixEnd(movesForward: navigator.offset(at: point) > anchor.location + anchor.length / 2)
        }
        extend(to: point, navigator: navigator)
    }

    @MainActor
    mutating func extend(by movement: TextNavigator.Movement, pageHeight: CGFloat, navigator: TextNavigator) {
        fixEnd(movesForward: navigator.isForward(movement.direction, at: anchor.location))
        guard let head else { return }
        let target = navigator.position(moving: movement, from: head, pageHeight: pageHeight)
        if movement.distance.keepsSelection, (head.offset < anchor.location) != (target.offset < anchor.location),
           head.offset != anchor.location, target.offset != anchor.location
        {
            // From the end of a word to the beginning of its line, the word stays selected.
            anchor.location = head.offset
        }
        self.head = target
    }

    /// Decides which end moves. From then on, words and paragraphs are not selected as a whole anymore.
    private mutating func fixEnd(movesForward: Bool) {
        let range = range
        let isHeadLast = head.map { $0.offset >= anchor.location } ?? movesForward
        if head == nil {
            head = TextNavigator.Position(offset: isHeadLast ? NSMaxRange(range) : range.location)
        }
        anchor = NSRange(location: isHeadLast ? range.location : NSMaxRange(range), length: 0)
        granularity = .character
    }

    /// Forgets positions on the screen after the layout has changed.
    mutating func layoutDidChange() {
        head?.lineEnd = nil
        head?.column = nil
    }

    /// Moves the horizontal position along with wide content.
    mutating func contentDidScroll(by distance: CGFloat) {
        head?.column? -= distance
    }
}

extension TextNavigator.Movement {
    /// The keyboard commands that change a selection.
    static let commands: [Selector: Self] = [
        #selector(NSResponder.moveBackwardAndModifySelection): Self(distance: .character, direction: .backward),
        #selector(NSResponder.moveForwardAndModifySelection): Self(distance: .character, direction: .forward),
        #selector(NSResponder.moveLeftAndModifySelection): Self(distance: .character, direction: .left),
        #selector(NSResponder.moveRightAndModifySelection): Self(distance: .character, direction: .right),
        #selector(NSResponder.moveWordBackwardAndModifySelection): Self(distance: .word, direction: .backward),
        #selector(NSResponder.moveWordForwardAndModifySelection): Self(distance: .word, direction: .forward),
        #selector(NSResponder.moveWordLeftAndModifySelection): Self(distance: .word, direction: .left),
        #selector(NSResponder.moveWordRightAndModifySelection): Self(distance: .word, direction: .right),
        #selector(NSResponder.moveUpAndModifySelection): Self(distance: .line, direction: .backward),
        #selector(NSResponder.moveDownAndModifySelection): Self(distance: .line, direction: .forward),
        #selector(NSResponder.pageUpAndModifySelection): Self(distance: .page, direction: .backward),
        #selector(NSResponder.pageDownAndModifySelection): Self(distance: .page, direction: .forward),
        #selector(NSResponder.moveToBeginningOfLineAndModifySelection): Self(distance: .lineBoundary, direction: .backward),
        #selector(NSResponder.moveToEndOfLineAndModifySelection): Self(distance: .lineBoundary, direction: .forward),
        #selector(NSResponder.moveToLeftEndOfLineAndModifySelection): Self(distance: .lineBoundary, direction: .left),
        #selector(NSResponder.moveToRightEndOfLineAndModifySelection): Self(distance: .lineBoundary, direction: .right),
        #selector(NSResponder.moveParagraphBackwardAndModifySelection): Self(distance: .paragraph, direction: .backward),
        #selector(NSResponder.moveParagraphForwardAndModifySelection): Self(distance: .paragraph, direction: .forward),
        #selector(NSResponder.moveToBeginningOfParagraphAndModifySelection): Self(distance: .paragraph, direction: .backward),
        #selector(NSResponder.moveToEndOfParagraphAndModifySelection): Self(distance: .paragraph, direction: .forward),
        #selector(NSResponder.moveToBeginningOfDocumentAndModifySelection): Self(distance: .document, direction: .backward),
        #selector(NSResponder.moveToEndOfDocumentAndModifySelection): Self(distance: .document, direction: .forward),
    ]
}
#endif
