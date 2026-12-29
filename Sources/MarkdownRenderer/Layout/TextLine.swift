#if !os(watchOS)
import CoreGraphics
import Foundation

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// A single line of a laid out text.
///
/// Positions are taken from the line fragments. `NSTextLayoutManager` ignores the indentation and the alignment of a line
/// when it is asked for an insertion point, and `NSTextSelectionNavigation` relies on it.
struct TextLine {
    // MARK: - Public Properties
    let fragment: NSTextLineFragment
    /// The frame in the coordinate system of the content.
    let frame: CGRect
    /// The characters in this line, including the space or line break at its end.
    let range: NSRange

    var baseline: CGFloat { frame.minY + fragment.glyphOrigin.y }
    var isFirstInParagraph: Bool { range.location == paragraphStart }

    // MARK: - Private Properties
    /// The difference between an offset in the content and one in the paragraph of the line fragment.
    private let paragraphStart: Int

    /// The last insertion point in this line. The one after a line break is in the next line.
    private var lastOffset: Int {
        let end = NSMaxRange(range)
        guard range.length > 0 else { return end }
        let last = string.character(at: end - paragraphStart - 1)
        return CharacterSet.newlines.contains(Unicode.Scalar(last) ?? " ") ? end - 1 : end
    }

    private var string: NSString { fragment.attributedString.string as NSString }

    // MARK: - Methods
    /// - Parameter equalHeight: The height of all lines if they are equally high, or `nil`.
    static func lines(
        in layoutManager: NSTextLayoutManager,
        storage: NSTextContentStorage,
        equalHeight: CGFloat?,
    ) -> [TextLine] {
        var lines: [TextLine] = []
        let start = storage.documentRange.location
        layoutManager.enumerateTextLayoutFragments(from: nil, options: [.ensuresExtraLineFragment]) { layoutFragment in
            let origin = layoutFragment.layoutFragmentFrame.origin
            let paragraphStart = storage.offset(from: start, to: layoutFragment.rangeInElement.location)
            for fragment in layoutFragment.textLineFragments {
                let range = fragment.characterRange
                var frame = fragment.typographicBounds.offsetBy(dx: origin.x, dy: origin.y)
                if range.length == 0, let equalHeight {
                    // TextKit ignores the paragraph style for an empty line at the end and makes it too low.
                    frame.origin.y = CGFloat(lines.count) * equalHeight
                    frame.size.height = equalHeight
                }
                lines.append(TextLine(
                    fragment: fragment,
                    frame: frame,
                    range: NSRange(location: paragraphStart + range.location, length: range.length),
                    paragraphStart: paragraphStart,
                ))
            }
            return true
        }
        return lines
    }

    /// The horizontal position of the insertion point before a character.
    func position(of offset: Int) -> CGFloat {
        let index = boundary(before: min(max(offset, range.location), NSMaxRange(range)))
        return frame.minX + fragment.locationForCharacter(at: index - paragraphStart).x
    }

    /// The insertion point that is closest to a horizontal position.
    func textOffset(closestTo x: CGFloat) -> Int {
        // The reported character is only nearly correct. Where the writing direction changes, the closest insertion point
        // can be many characters away from it. The limit matters for lines of code with thousands of characters.
        let hit = fragment.characterIndex(for: CGPoint(x: x - frame.minX, y: frame.height / 2))
        // To the right of a line in a monospaced font, TextKit sometimes finds no character instead of the last one.
        let index = hit == NSNotFound ? lastOffset : hit + paragraphStart
        let end = min(index + 500, lastOffset)
        var offset = boundary(before: max(index - 500, range.location))
        var closest = offset
        var distance = CGFloat.infinity
        while offset <= end {
            let candidate = abs(position(of: offset) - x)
            if candidate < distance {
                (closest, distance) = (offset, candidate)
            }
            let next = boundary(after: offset)
            guard next > offset else { break }
            offset = next
        }
        return closest
    }

    /// Moves an offset to the beginning of an emoji or of a letter with combining characters.
    private func boundary(before offset: Int) -> Int {
        let index = offset - paragraphStart
        guard index > 0, index < string.length else { return max(offset, paragraphStart) }
        return string.rangeOfComposedCharacterSequence(at: index).location + paragraphStart
    }

    private func boundary(after offset: Int) -> Int {
        let index = offset - paragraphStart
        guard index >= 0, index < string.length else { return offset }
        return NSMaxRange(string.rangeOfComposedCharacterSequence(at: index)) + paragraphStart
    }
}
#endif
