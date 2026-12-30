#if !os(watchOS)
import CoreGraphics
import Foundation

/// The background of the part of an inline code span that is on one line.
///
/// Only the ends of the span are rounded, so a wrapped span is recognizable as one element.
struct CodeBackground {
    // MARK: - Public Properties
    let rect: CGRect
    let path: CGPath
    /// The first character on this line, which decides how the background appears while streaming.
    let textOffset: Int

    // MARK: - Methods
    static func backgrounds(
        for span: ComposedText.CodeSpan,
        isRightToLeft: Bool,
        geometry: TextGeometry,
        lines: [TextLine],
    ) -> [CodeBackground] {
        let segments = geometry.segments(for: span.range)
        return segments.enumerated().map { index, segment in
            let startsHere = index == 0
            let endsHere = index == segments.count - 1
            let isLeftRounded = isRightToLeft ? endsHere : startsHere
            let isRightRounded = isRightToLeft ? startsHere : endsHere

            let line = lines.first { $0.frame.minY == segment.frame.minY }
            let isAtLineStart = line.map { segment.frame.minX - $0.frame.minX < 0.5 } ?? false
            let added = span.addedSpace(
                in: segments.count == 1 ? segment.frame.width : nil,
                isRightToLeft: isRightToLeft,
                isAtLineStart: isAtLineStart,
                containsEnd: endsHere,
            )
            // Only the ends of the span have a padding. In between, the background reaches to the edge of the line.
            let left = isLeftRounded ? segment.frame.minX + added.left - span.padding : segment.frame.minX
            let right = isRightRounded
                ? segment.frame.maxX - added.right + span.padding
                : min(segment.frame.maxX, geometry.width ?? .infinity)
            let baseline = segment.frame.minY + segment.baseline - span.baselineOffset
            let rect = CGRect(
                x: left,
                y: baseline - span.ascent,
                width: max(0, right - left),
                height: span.ascent + span.descent,
            )
            return CodeBackground(
                rect: rect,
                path: path(rect, radius: span.padding, left: isLeftRounded, right: isRightRounded),
                textOffset: max(span.range.location, line?.range.location ?? 0),
            )
        }
    }

    private static func path(_ rect: CGRect, radius: CGFloat, left: Bool, right: Bool) -> CGPath {
        let radius = min(radius, rect.width / 2, rect.height / 2)
        let leftRadius = left ? radius : 0
        let rightRadius = right ? radius : 0
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.minX + leftRadius, y: rect.minY))
        path.addArc(tangent1End: rect.topRight, tangent2End: rect.bottomRight, radius: rightRadius)
        path.addArc(tangent1End: rect.bottomRight, tangent2End: rect.bottomLeft, radius: rightRadius)
        path.addArc(tangent1End: rect.bottomLeft, tangent2End: rect.origin, radius: leftRadius)
        path.addArc(tangent1End: rect.origin, tangent2End: rect.topRight, radius: leftRadius)
        path.closeSubpath()
        return path
    }
}

extension ComposedText.CodeSpan {
    // MARK: - Public Properties
    /// The space added after a glyph. It contains the padding and a small gap to the surrounding text.
    var kern: CGFloat { padding * 1.25 }

    // MARK: - Methods
    /// How much of the added space TextKit counts as a part of the code.
    ///
    /// It puts the boundary between two characters into the middle of the space, unless a line ends there or the writing
    /// direction changes. Comparing the area with the width of the code shows what happened.
    fileprivate func addedSpace(
        in areaWidth: CGFloat?,
        isRightToLeft: Bool,
        isAtLineStart: Bool,
        containsEnd: Bool,
    ) -> (left: CGFloat, right: CGFloat) {
        let total = max(0, areaWidth.map { $0 - width } ?? kern / 2)
        if isRightToLeft {
            // The space is added after the last character. If that one is on another line, the padding has to be smaller,
            // because it would cover the space to the previous word.
            let right = containsEnd ? min(kern, total) : padding / 2
            return (containsEnd ? total - right : 0, right)
        }
        let left = isAtLineStart ? 0 : min(kern / 2, total)
        return (left, total - left)
    }
}

extension CGRect {
    fileprivate var topRight: CGPoint { CGPoint(x: maxX, y: minY) }
    fileprivate var bottomLeft: CGPoint { CGPoint(x: minX, y: maxY) }
    fileprivate var bottomRight: CGPoint { CGPoint(x: maxX, y: maxY) }
}
#endif
