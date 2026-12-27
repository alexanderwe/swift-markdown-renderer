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
    let fragment: NSTextLineFragment
    /// The frame in the coordinate system of the content.
    let frame: CGRect
    /// The characters in this line, including the space or line break at its end.
    let range: NSRange
    /// The difference between an offset in the content and one in the paragraph of the line fragment.
    private let paragraphStart: Int

    var baseline: CGFloat { frame.minY + fragment.glyphOrigin.y }

    static func lines(in layoutManager: NSTextLayoutManager, storage: NSTextContentStorage) -> [TextLine] {
        var lines: [TextLine] = []
        let start = storage.documentRange.location
        layoutManager.enumerateTextLayoutFragments(from: nil, options: [.ensuresExtraLineFragment]) { layoutFragment in
            let origin = layoutFragment.layoutFragmentFrame.origin
            let paragraphStart = storage.offset(from: start, to: layoutFragment.rangeInElement.location)
            for fragment in layoutFragment.textLineFragments {
                let range = fragment.characterRange
                lines.append(TextLine(
                    fragment: fragment,
                    frame: fragment.typographicBounds.offsetBy(dx: origin.x, dy: origin.y),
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
        let index = fragment.characterIndex(for: CGPoint(x: x - frame.minX, y: frame.height / 2)) + paragraphStart
        let current = boundary(before: min(max(index, range.location), NSMaxRange(range)))
        // The reported character is next to the position, but not always on the correct side of it.
        let candidates = [current, boundary(before: current - 1), boundary(after: current), range.location, lastOffset]
        return candidates
            .filter { $0 >= range.location && $0 <= lastOffset }
            .min { abs(position(of: $0) - x) < abs(position(of: $1) - x) } ?? range.location
    }

    /// The last insertion point in this line. The one after a line break is in the next line.
    private var lastOffset: Int {
        let end = NSMaxRange(range)
        guard range.length > 0 else { return end }
        let last = string.character(at: end - paragraphStart - 1)
        return CharacterSet.newlines.contains(Unicode.Scalar(last) ?? " ") ? end - 1 : end
    }

    private var string: NSString { fragment.attributedString.string as NSString }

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
