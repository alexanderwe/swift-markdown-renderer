#if canImport(UIKit) && !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore

@MainActor
extension DocumentLayout {
    func isRightToLeft(at offset: Int) -> Bool {
        unitIndex(forTextOffset: offset).map { units[$0].key.identity.isRightToLeft } ?? false
    }

    /// The position in the line above or below that is closest to an offset.
    func textOffset(inLineNextTo offset: Int, isBelow: Bool) -> Int {
        guard let index = unitIndex(forTextOffset: offset) else { return offset }
        let caret = caretRect(at: offset)
        let y = isBelow ? caret.maxY + 1 : caret.minY - 1
        if (units[index].frame.minY ..< units[index].frame.maxY).contains(y) {
            let result = textOffset(closestTo: CGPoint(x: caret.minX, y: y))
            if isBelow ? result > offset : result < offset { return result }
        }

        let neighbors = isBelow ? Array(units[(index + 1)...].prefix(10)) : units[..<index].suffix(10).reversed()
        guard let unit = neighbors.first(where: { $0.segment.textRange.length > 0 }) else {
            return isBelow ? units.last.map { NSMaxRange($0.segment.textRange) } ?? offset : 0
        }
        return textOffset(closestTo: CGPoint(x: caret.minX, y: isBelow ? unit.frame.minY + 1 : unit.frame.maxY - 1))
    }

    /// Whether the two ends of a selection are not cut off by the edges of wide content.
    func visibleEnds(of range: NSRange) -> (start: Bool, end: Bool) {
        func isVisible(_ offset: Int, inUnitAt textOffset: Int) -> Bool {
            guard let unit = unitIndex(forTextOffset: textOffset).map({ units[$0] }), unit.isClipped, let content = unit.content
            else { return true }
            let caret = unit.documentRect(for: content.caretRect(at: offset - unit.segment.textRange.location))
            return unit.visibleFrame.minX - 1 ... unit.visibleFrame.maxX + 1 ~= caret.minX
        }
        guard range.length > 0 else { return (true, true) }
        return (
            isVisible(range.location, inUnitAt: range.location),
            isVisible(NSMaxRange(range), inUnitAt: NSMaxRange(range) - 1),
        )
    }

    /// The areas to highlight for a selection. Those far away from the visible area are left out, except for the first
    /// and the last one, which determine where the handles are.
    ///
    /// Selecting a whole book would otherwise have to find the position of every line.
    func selectionRects(for range: NSRange, near area: CGRect) -> [CGRect] {
        guard range.length > 0, let first = unitIndex(forTextOffset: range.location),
              let last = unitIndex(forTextOffset: NSMaxRange(range) - 1)
        else { return [] }
        guard last - first > 100 else { return selectionRects(for: range) }
        let nearby = unitIndices(in: area).clamped(to: first + 1 ..< last)
        return ([first] + nearby + [last]).flatMap { index in
            let unitRange = units[index].segment.textRange
            // Includes the line break at the end, which extends the highlight up to the edge.
            return selectionRects(for: NSIntersectionRange(
                range,
                NSRange(location: unitRange.location, length: unitRange.length + 1),
            ))
        }
    }
}
#endif
