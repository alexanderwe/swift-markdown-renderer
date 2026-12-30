#if !os(watchOS)
import CoreGraphics
import MarkdownRendererCore

/// A code block, a table or a formula that is wider than the space for it and scrolls horizontally.
struct WideContent: Identifiable, Equatable {
    // MARK: - Public Properties
    /// The first segment. All segments of a long code block or table move together.
    let id: MarkdownSegment.ID
    /// The units in ``DocumentLayout/units``.
    let units: Range<Int>
    /// The area in which the content is visible, including the padding around it.
    let frame: CGRect
    /// The distance between the left edge of the content and the left edge of the space for it.
    let offset: CGFloat
    /// The offset at which the right edge is visible.
    let maximumOffset: CGFloat
    /// Whether people start to read at the right edge.
    let startsAtRightEdge: Bool

    // MARK: - Methods
    func clamped(_ offset: CGFloat) -> CGFloat {
        min(max(0, offset), maximumOffset)
    }

    /// Returns the offset closest to the current one that shows an area of the document, or its beginning if it is too wide.
    func offset(showing rect: CGRect, margin: CGFloat = 24) -> CGFloat {
        let margin = min(margin, max(0, (frame.width - rect.width) / 2))
        let toLeft = rect.minX - margin - frame.minX
        let toRight = rect.maxX + margin - frame.maxX
        let movement: CGFloat =
            if rect.width > frame.width {
                startsAtRightEdge ? toRight : toLeft
            } else {
                toLeft < 0 ? toLeft : max(0, toRight)
            }
        return clamped(offset + movement)
    }

    /// Returns the next offset while a selection is dragged to one of the edges. The further the drag goes, the faster it moves.
    func offset(selectingAt x: CGFloat, margin: CGFloat) -> CGFloat {
        let distance = max(0, x - frame.maxX + margin) - max(0, frame.minX + margin - x)
        return clamped(offset + distance / 4)
    }
}

extension LayoutUnit {
    /// Identifies everything that scrolls together with this unit.
    var wideContentID: MarkdownSegment.ID { segment.blockStart }

    /// How much wider the content is than the space for it, or 0 if it fits.
    var excessWidth: CGFloat {
        // The width of the content is rounded up, but the width of the unit is not.
        let difference = (content?.size.width ?? 0) - frame.width
        return difference < 1 ? 0 : difference
    }

    /// The width of the part that has to be scrolled into view.
    var hiddenWidth: CGFloat { isOverflowing ? 0 : excessWidth }

    /// Code has the same direction everywhere, but a table in a right-to-left document starts on the right.
    var startsAtRightEdge: Bool {
        if case .table = segment.content { key.identity.isRightToLeft } else { false }
    }

    /// Whether the content has to be cut off at the edges of ``visibleFrame``.
    var isClipped: Bool {
        // Short lines also move if another part of the same block is wide.
        !isOverflowing && (hiddenWidth > 0 || contentOffset != 0)
    }

    /// The area between the left and the right edge of the background.
    fileprivate var paddedFrame: CGRect {
        let left = key.identity.isRightToLeft ? padding.trailing : padding.leading
        return CGRect(
            x: frame.minX - left,
            y: frame.minY,
            width: frame.width + padding.leading + padding.trailing,
            height: frame.height,
        )
    }

    /// The area in which the content is visible. Wide content extends into the padding, so that it disappears at the edge of
    /// the background and not somewhere inside of it.
    var visibleFrame: CGRect {
        if isClipped { return paddedFrame }
        guard isOverflowing, let content else { return frame }
        return frame.union(CGRect(
            x: frame.minX - contentOffset,
            y: frame.minY,
            width: content.size.width,
            height: frame.height,
        ))
    }
}

extension DocumentLayout {
    /// The wide content in a vertical range, from top to bottom.
    func wideContents(in rect: CGRect) -> [WideContent] {
        var result: [WideContent] = []
        for index in unitIndices(in: rect) where !(result.last?.units.contains(index) ?? false) {
            if let content = wideContent(ofUnitAt: index) { result.append(content) }
        }
        return result
    }

    /// The wide content at a point, which can also be in the padding.
    func wideContent(at point: CGPoint) -> WideContent? {
        guard let index = unitIndex(closestTo: point.y) else { return nil }
        return wideContent(ofUnitAt: index).flatMap { $0.frame.contains(point) ? $0 : nil }
    }

    func wideContent(_ id: MarkdownSegment.ID) -> WideContent? {
        units.firstIndex { $0.id == id }.flatMap(wideContent(ofUnitAt:))
    }

    /// Returns `nil` if there is enough space for the content.
    func wideContent(ofUnitAt index: Int) -> WideContent? {
        let id = units[index].wideContentID
        let start = units[..<index].lastIndex { $0.wideContentID != id }.map { $0 + 1 } ?? 0
        let end = units[index...].firstIndex { $0.wideContentID != id } ?? units.count
        let maximumOffset = units[start ..< end].lazy.map(\.hiddenWidth).max() ?? 0
        guard maximumOffset > 0 else { return nil }
        let (first, last) = (units[start], units[end - 1])
        return WideContent(
            id: id,
            units: start ..< end,
            frame: CGRect(
                x: first.paddedFrame.minX,
                y: first.frame.minY - first.padding.top,
                width: first.paddedFrame.width,
                height: last.frame.maxY + last.padding.bottom - first.frame.minY + first.padding.top,
            ),
            offset: first.contentOffset,
            maximumOffset: maximumOffset,
            startsAtRightEdge: first.startsAtRightEdge,
        )
    }
}

/// The layer that cuts off wide content. Scrolling only changes the ``bounds``.
struct ClipArea {
    // MARK: - Public Properties
    let frame: CGRect
    /// The visible part in the coordinate system of the content.
    let bounds: CGRect

    // MARK: - Initializers
    /// Returns `nil` if nothing has to be cut off.
    init?(_ unit: LayoutUnit, drawingBounds: CGRect, displayScale: CGFloat) {
        guard unit.isClipped else { return nil }
        // Everything lies between two pixels. Otherwise, the text would be blurred.
        func rounded(_ value: CGFloat) -> CGFloat { (value * displayScale).rounded() / displayScale }
        let visible = unit.visibleFrame
        let minX = rounded(visible.minX)
        self.frame = CGRect(
            x: minX,
            // Accents and slanted glyphs can extend beyond the lines.
            y: rounded(unit.frame.minY) + drawingBounds.minY,
            width: rounded(visible.maxX) - minX,
            height: drawingBounds.height,
        )
        self.bounds = CGRect(
            origin: CGPoint(x: rounded(minX - unit.frame.minX + unit.contentOffset), y: drawingBounds.minY),
            size: frame.size,
        )
    }

    // MARK: - Methods
    /// Divides the content into columns, and returns the visible ones with their index.
    ///
    /// The columns do not depend on the position, so that scrolling only moves them. What becomes visible for the first time is
    /// drawn once, and content that nobody scrolls needs hardly more memory than what is visible.
    func columns(of drawingBounds: CGRect) -> [(index: Int, rect: CGRect)] {
        // While a window is resized, the text is not drawn again for every step.
        let width = max(1, (frame.width / 128).rounded(.up)) * 128
        guard drawingBounds.width > width else { return [(0, drawingBounds)] }
        let isScrolled = bounds.minX > 0
        let margin = isScrolled ? frame.width / 2 : 0
        let count = Int((drawingBounds.width / width).rounded(.up))
        return (0 ..< count).compactMap { index in
            let minX = drawingBounds.minX + CGFloat(index) * width
            guard minX < bounds.maxX + margin, minX + width > bounds.minX - margin else { return nil }
            let rect = CGRect(
                x: minX,
                y: drawingBounds.minY,
                width: min(width, drawingBounds.maxX - minX),
                height: drawingBounds.height,
            )
            return (index, rect)
        }
    }
}
#endif
