#if !os(watchOS)
import CoreGraphics

/// What a ``DocumentController`` knows about the size of its document for the widths its container has asked about.
///
/// A container often asks again after the view was laid out with a different width, for example because the text is narrower
/// than the available space. The layout for its question is gone by then. Without this memory, it could get an estimate
/// although the size was already known, and the view would keep the wrong size.
struct MeasuredSizes {
    // MARK: - Public Properties
    /// The widths for which the last answer was an estimate, starting with the oldest one.
    private(set) var estimatedWidths: [CGFloat] = []

    // MARK: - Private Properties
    /// Resizing a window asks about a new width in every frame.
    private static let limit = 8

    private var exact: [(width: CGFloat, size: CGSize)] = []

    // MARK: - Methods
    func exactSize(for width: CGFloat) -> CGSize? {
        exact.first { $0.width == width }?.size
    }

    /// Remembers the size of a layout, or that somebody has to find it out if the layout is not complete.
    ///
    /// - Returns: Whether the real size is known now after the last answer was an estimate.
    @discardableResult
    mutating func insert(_ layout: DocumentLayout, for width: CGFloat) -> Bool {
        let wasEstimated = estimatedWidths.contains(width)
        estimatedWidths.removeAll { $0 == width }
        if layout.isComplete {
            exact.removeAll { $0.width == width }
            exact = exact.suffix(Self.limit - 1) + [(width, layout.size)]
        } else if exactSize(for: width) == nil, width >= 1 {
            // Without any width, the question is only how small the view can become.
            estimatedWidths = estimatedWidths.suffix(3) + [width]
        }
        return wasEstimated && layout.isComplete
    }

    mutating func removeAll() {
        self = MeasuredSizes()
    }
}
#endif
