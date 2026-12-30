#if canImport(UIKit) && !os(tvOS) && !os(watchOS)
import UIKit

// The system describes positions with subclasses of these empty classes. They contain UTF-16 offsets in the text of the
// document.

final class UIKitTextPosition: UITextPosition {
    // MARK: - Public Properties
    let offset: Int

    // MARK: - Initializers
    init(_ offset: Int) {
        self.offset = offset
    }
}

final class UIKitTextRange: UITextRange {
    // MARK: - Public Properties
    let range: NSRange

    override var start: UITextPosition { UIKitTextPosition(range.location) }
    override var end: UITextPosition { UIKitTextPosition(NSMaxRange(range)) }
    override var isEmpty: Bool { range.length == 0 }

    override var hash: Int { range.hashValue }

    // MARK: - Initializers
    init(_ range: NSRange) {
        self.range = range
    }

    // MARK: - Methods
    /// The system compares ranges to find out whether the selection has changed.
    override func isEqual(_ object: Any?) -> Bool {
        (object as? UIKitTextRange)?.range == range
    }
}

final class UIKitSelectionRect: UITextSelectionRect {
    // MARK: - Public Properties
    override var rect: CGRect { frame }
    override var writingDirection: NSWritingDirection { isRightToLeft ? .rightToLeft : .leftToRight }
    override var containsStart: Bool { isFirst }
    override var containsEnd: Bool { isLast }
    override var isVertical: Bool { false }

    // MARK: - Private Properties
    private let frame: CGRect
    private let isRightToLeft: Bool
    private let isFirst: Bool
    private let isLast: Bool

    // MARK: - Initializers
    init(_ frame: CGRect, isRightToLeft: Bool, isFirst: Bool, isLast: Bool) {
        self.frame = frame
        self.isRightToLeft = isRightToLeft
        self.isFirst = isFirst
        self.isLast = isLast
    }
}
#endif
