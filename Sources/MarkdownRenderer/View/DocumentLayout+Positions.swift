#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore

/// Positions in the whole document. All ranges and offsets refer to ``MarkdownDocument/text``.
@MainActor
extension DocumentLayout {
    func textOffset(closestTo point: CGPoint) -> Int {
        guard let index = unitIndex(closestTo: point.y) else { return 0 }
        let unit = units[index]
        guard let content = unit.content else { return unit.segment.textRange.location }
        return unit.segment.textRange.location + content.textOffset(closestTo: unit.contentPoint(for: point))
    }

    /// Moves a point to the edge of wide content if it lies outside. A selection must not reach text that is cut off there.
    func visiblePoint(closestTo point: CGPoint) -> CGPoint {
        guard let unit = unitIndex(closestTo: point.y).map({ units[$0] }), unit.isClipped else { return point }
        return CGPoint(x: min(max(unit.visibleFrame.minX, point.x), unit.visibleFrame.maxX), y: point.y)
    }

    /// The position of the insertion point before a character. The width is always 0.
    func caretRect(at offset: Int) -> CGRect {
        guard let index = unitIndex(forTextOffset: offset) else { return .zero }
        let unit = units[index]
        let range = unit.segment.textRange
        guard let content = unit.content else { return CGRect(origin: unit.frame.origin, size: CGSize(width: 0, height: 20)) }
        return unit.documentRect(for: content.caretRect(at: min(max(0, offset - range.location), range.length)))
    }

    /// The areas to highlight for a selection, from top to bottom.
    func selectionRects(for range: NSRange) -> [CGRect] {
        guard range.length > 0, let first = unitIndex(forTextOffset: range.location) else { return [] }
        var result: [CGRect] = []
        for unit in units[first...] {
            let unitRange = unit.segment.textRange
            guard unitRange.location < NSMaxRange(range) else { break }
            let continues = NSMaxRange(range) > NSMaxRange(unitRange)
            guard let content = unit.content else {
                result.append(unit.frame)
                continue
            }
            let selected = NSIntersectionRange(range, unitRange)
            guard selected.length > 0 else { continue }
            let relative = NSRange(location: selected.location - unitRange.location, length: selected.length)
            var rects = content.selectionRects(for: relative).map(unit.documentRect(for:))
            let isCode = if case .code = unit.segment.content { true } else { false }
            // Like in a system text view, a selected line ending is highlighted up to the edge.
            for index in rects.indices where index == rects.count - 1 ? continues : isCode {
                rects[index] = rects[index].extended(to: unit.visibleFrame, isRightToLeft: unit.key.identity.isRightToLeft)
            }
            result += rects.map { $0.intersection(unit.visibleFrame) }.filter { !$0.isNull && $0.width > 0 }
        }
        return result
    }

    /// The areas covered by the text itself, for example to highlight a link.
    func textRects(for range: NSRange) -> [CGRect] {
        guard let first = unitIndex(forTextOffset: range.location) else { return [] }
        return units[first...].prefix { $0.segment.textRange.location < NSMaxRange(range) }.flatMap { unit in
            let selected = NSIntersectionRange(range, unit.segment.textRange)
            guard selected.length > 0, let content = unit.content else { return [CGRect]() }
            let relative = NSRange(location: selected.location - unit.segment.textRange.location, length: selected.length)
            return content.textRects(for: relative)
                .map { unit.documentRect(for: $0).intersection(unit.visibleFrame) }
                .filter { !$0.isNull }
        }
    }

    func link(at point: CGPoint) -> UnitLink? {
        let unit = units[unitIndices(in: CGRect(origin: point, size: .zero))].first { $0.frame.contains(point) }
        return unit.flatMap { unit in unit.content?.link(at: unit.contentPoint(for: point)).map(unit.documentLink) }
    }
}

extension LayoutUnit {
    /// The point in the coordinate system of the content.
    func contentPoint(for point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - frame.minX + contentOffset, y: point.y - frame.minY)
    }

    func documentRect(for rect: CGRect) -> CGRect {
        rect.offsetBy(dx: frame.minX - contentOffset, dy: frame.minY)
    }

    /// The same link with a range in the text of the document.
    func documentLink(_ link: UnitLink) -> UnitLink {
        UnitLink(
            destination: link.destination,
            range: NSRange(location: segment.textRange.location + link.range.location, length: link.range.length),
        )
    }
}

extension UnitLink {
    var url: URL? { URL(string: destination) }
}

extension CGRect {
    fileprivate func extended(to frame: CGRect, isRightToLeft: Bool) -> CGRect {
        let minX = isRightToLeft ? min(minX, frame.minX) : minX
        let maxX = isRightToLeft ? maxX : max(maxX, frame.maxX)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: height)
    }
}
#endif
