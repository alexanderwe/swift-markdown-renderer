#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore

/// The sizes of the views that replace blocks. The layout only needs these values, so it can run on any thread.
struct CustomBlockSizes: Sendable {
    /// What is known about a block.
    struct Entry: Sendable {
        // MARK: - Public Properties
        /// The length of the text of the whole block.
        let textLength: Int
        /// The most recent sizes with the width that was available for them, starting with the last one.
        fileprivate(set) var measurements: [(width: CGFloat, size: CGSize)] = []

        // MARK: - Private Properties
        fileprivate let kind: CustomBlockKind

        /// What to assume without a measurement.
        fileprivate var estimatedHeight: CGFloat = 200

        // MARK: - Methods
        func metrics(width: CGFloat) -> CustomBlockMetrics {
            var size = CGSize(width: width.isUnlimited ? 300 : width, height: estimatedHeight)
            if let known = measurements.first(where: { $0.width == width }) ?? measurements.first {
                // A view that has used all of the available width probably does so again.
                size = CGSize(
                    width: known.size.width < known.width ? min(known.size.width, width) : width,
                    height: known.size.height,
                )
            }
            return CustomBlockMetrics(size: size, textLength: textLength)
        }
    }

    // MARK: - Public Properties
    private(set) var entries: [MarkdownSegment.ID: Entry] = [:]

    var isEmpty: Bool { entries.isEmpty }

    /// Whether there are views without any measurement.
    var containsEstimates: Bool { entries.values.contains(where: \.measurements.isEmpty) }

    // MARK: - Private Properties
    /// The first height of every kind, because the views for the same kind often look alike.
    private var typicalHeights: [CustomBlockKind: CGFloat] = [:]

    // MARK: - Initializers
    /// - Parameter previous: The sizes for a shorter version of the same document, which are good estimates.
    init(_ blocks: [CustomBlock] = [], previous: CustomBlockSizes? = nil) {
        typicalHeights = previous?.typicalHeights ?? [:]
        for block in blocks {
            let measurements = previous?.entries[block.id]?.measurements ?? []
            entries[block.id] = Entry(textLength: block.textRange.length, measurements: measurements, kind: block.kind)
        }
    }

    // MARK: - Methods
    mutating func set(_ size: CGSize, width: CGFloat, for id: MarkdownSegment.ID) {
        guard let entry = entries[id] else { return }
        entries[id]?.measurements = [(width, size)] + entry.measurements.filter { $0.width != width }.prefix(2)
        if typicalHeights[entry.kind] == nil { typicalHeights[entry.kind] = size.height }
    }

    mutating func remove(_ id: MarkdownSegment.ID) {
        entries[id] = nil
    }

    /// The space for a segment, or `nil` if it is not replaced.
    func entry(for segment: MarkdownSegment) -> Entry? {
        guard !entries.isEmpty, var entry = entries[segment.blockStart] else { return nil }
        guard segment.id == segment.blockStart else {
            // The view is in the place of the first segment, and all others disappear.
            return Entry(textLength: segment.textRange.length, measurements: [(.infinity, .zero)], kind: entry.kind)
        }
        entry.estimatedHeight = typicalHeights[entry.kind] ?? entry.estimatedHeight
        return entry
    }
}

extension CGFloat {
    /// Whether a width in the layout is the very large one that stands in for infinity.
    var isUnlimited: Bool { self >= 100_000 }
}

/// Everything about the view of a block that influences the layout.
struct CustomBlockMetrics: Sendable, Hashable {
    let size: CGSize
    let textLength: Int
}

extension LayoutUnit {
    /// Whether the unit is replaced by a view that is in the place of another one.
    var isHidden: Bool { key.identity.customBlock != nil && segment.id != segment.blockStart }
}

/// The space for a view of the app. In a selection, it behaves like a single large character.
final class CustomBlockContent: UnitContent {
    // MARK: - Public Properties
    let size: CGSize
    let firstBaseline: CGFloat
    let drawingBounds = CGRect.zero
    let reusableWidths: ClosedRange<CGFloat>
    let attachments: [UnitAttachment] = []
    /// The length of the text of the whole block, which can be longer than that of the unit.
    let textLength: Int

    // MARK: - Private Properties
    private let isRightToLeft: Bool
    private let frame: CGRect

    // MARK: - Initializers
    /// - Parameters:
    ///   - width: The available width.
    ///   - firstBaseline: The baseline of a first line of text, next to which the marker of a list item is.
    init(_ metrics: CustomBlockMetrics, width: CGFloat, isRightToLeft: Bool, firstBaseline: CGFloat) {
        self.size = metrics.size
        self.textLength = metrics.textLength
        self.isRightToLeft = isRightToLeft
        self.firstBaseline = firstBaseline
        self.reusableWidths = width ... width
        self.frame = CGRect(origin: CGPoint(x: isRightToLeft ? width - metrics.size.width : 0, y: 0), size: metrics.size)
    }

    // MARK: - Methods
    func draw(in _: CGContext, dirtyRect _: CGRect, environment _: DrawingEnvironment) {}

    func textOffset(closestTo point: CGPoint) -> Int {
        point.y < size.height / 2 ? 0 : textLength
    }

    func selectionRects(for range: NSRange) -> [CGRect] {
        textRects(for: range)
    }

    func textRects(for _: NSRange) -> [CGRect] {
        frame.isEmpty ? [] : [frame]
    }

    func caretRect(at offset: Int) -> CGRect {
        let isLeft = (offset <= 0) != isRightToLeft
        return CGRect(x: isLeft ? frame.minX : frame.maxX, y: 0, width: 0, height: size.height)
    }

    func link(at _: CGPoint) -> UnitLink? { nil }

    func links() -> [UnitLink] { [] }
}
#endif
