#if !os(watchOS)
import MarkdownRendererCore
import QuartzCore
import SwiftUI

/// The layers with the highlights of the app. They belong between the backgrounds of the text and the selection.
///
/// Shapes need no memory for pixels. The positions of the text are only looked up again for units with other highlights or
/// another layout, so scrolling is free.
@MainActor
final class HighlightLayers: NSObject, CALayerDelegate {
    // MARK: - Public Properties
    /// Contains all other layers in the coordinate system of the layout.
    let root = CALayer()
    private(set) var layers: [MarkdownSegment.ID: UnitHighlightLayer] = [:]

    // MARK: - Initializers
    override init() {
        super.init()
        root.delegate = self
    }

    // MARK: - Methods
    /// Shows the highlights of the units that touch an area.
    ///
    /// Has to be called with the current appearance or trait collection, because it decides about the colors.
    ///
    /// - Parameter reveals: The parts of the document that are still appearing. Their highlights appear with them.
    func show(
        _ highlights: HighlightList,
        in layout: DocumentLayout,
        area: CGRect,
        reveals: [Reveal],
        displayScale: CGFloat,
    ) {
        guard !highlights.isEmpty || !layers.isEmpty else { return }
        var unused = layers
        layers.removeAll(keepingCapacity: true)
        for unit in layout.units[layout.unitIndices(in: area)] {
            // The library does not know where the text in a view of the app is.
            guard let content = unit.content, !(content is CustomBlockContent) else { continue }
            let unitHighlights = highlights.relative(to: unit.segment)
            guard !unitHighlights.isEmpty else { continue }
            let layer = unused.removeValue(forKey: unit.id) ?? makeLayer()
            layer.move(to: unit)
            layer.show(
                unitHighlights,
                version: highlights.version,
                in: content,
                reveals: reveals.relative(to: unit.segment),
                displayScale: displayScale,
            )
            layers[unit.id] = layer
        }
        unused.values.forEach { $0.removeFromSuperlayer() }
    }

    /// Resolves all colors again for the next time.
    func setNeedsUpdate() {
        layers.values.forEach { $0.content = nil }
    }

    private func makeLayer() -> UnitHighlightLayer {
        let layer = UnitHighlightLayer()
        layer.delegate = self
        root.addSublayer(layer)
        return layer
    }

    /// Prevents that Core Animation fades or moves the layers when they change.
    func action(for _: CALayer, forKey _: String) -> (any CAAction)? {
        NSNull()
    }
}

/// Shows the highlights of a unit with one layer for all neighbors that look the same.
final class UnitHighlightLayer: CALayer {
    private struct HighlightShape {
        let color: Color
        let opacity: Double
        let path = CGMutablePath()
    }

    // MARK: - Public Properties
    /// How often the shapes were created, for tests.
    private(set) var updateCount = 0

    // MARK: - Private Properties
    /// The space around the text, because a shape that ends exactly at the letters looks cut off.
    private static let padding = CGSize(width: 2, height: 1)

    /// The content the shapes belong to, or `nil` if they are outdated.
    fileprivate var content: (any UnitContent)?
    private var highlights: [UnitHighlight] = []
    /// The version of the list with the highlights, which is much faster to compare.
    private var version: HighlightList.Version?
    private var isRevealing = false

    // MARK: - Methods
    fileprivate func move(to unit: LayoutUnit) {
        anchorPoint = .zero
        position = unit.frame.origin
        bounds = CGRect(origin: CGPoint(x: unit.contentOffset, y: 0), size: unit.frame.size)
        // Content that scrolls disappears at its edges.
        masksToBounds = unit.isClipped
    }

    @MainActor
    fileprivate func show(
        _ highlights: [UnitHighlight],
        version: HighlightList.Version,
        in content: any UnitContent,
        reveals: [Reveal],
        displayScale: CGFloat,
    ) {
        let hasSameHighlights = self.version == version || self.highlights == highlights
        self.version = version
        // Text that is still appearing looks different in every frame, and once more when it is finished.
        let isUnchanged = !isRevealing && reveals.isEmpty
        guard !isUnchanged || !hasSameHighlights || self.content !== content || contentsScale != displayScale else { return }
        (self.content, self.highlights, isRevealing) = (content, highlights, !reveals.isEmpty)
        updateCount += 1
        contentsScale = displayScale
        let shapes = shapes(for: highlights, in: content, reveals: reveals)
        var layers = sublayers as? [CAShapeLayer] ?? []
        while layers.count > shapes.count {
            layers.removeLast().removeFromSuperlayer()
        }
        while layers.count < shapes.count {
            let layer = CAShapeLayer()
            layer.delegate = delegate
            addSublayer(layer)
            layers.append(layer)
        }
        for (layer, shape) in zip(layers, shapes) {
            layer.contentsScale = displayScale
            layer.path = shape.path
            layer.fillColor = PlatformColor(shape.color).cgColor
            layer.opacity = Float(shape.opacity)
        }
    }

    @MainActor
    private func shapes(
        for highlights: [UnitHighlight],
        in content: any UnitContent,
        reveals: [Reveal],
    ) -> [HighlightShape] {
        var shapes: [HighlightShape] = []
        func add(_ path: CGPath, color: Color, opacity: Double) {
            if shapes.last?.color != color || shapes.last?.opacity != opacity {
                shapes.append(HighlightShape(color: color, opacity: opacity))
            }
            shapes.last?.path.addPath(path)
        }
        for highlight in highlights {
            let color = highlight.appearance.background
            let parts = highlight.parts(reveals: reveals)
            let partRects = parts.count == 1 ? [] : parts.flatMap { part in
                content.textRects(for: part.range).map { (rect: $0, opacity: part.opacity) }
            }
            for rect in content.textRects(for: highlight.range) where rect.width > 0 {
                let area = rect.insetBy(dx: -Self.padding.width, dy: -Self.padding.height)
                let path = highlight.appearance.shape.path(in: area).cgPath
                if parts.count == 1 {
                    add(path, color: color, opacity: parts[0].opacity)
                    continue
                }
                let partsOfLine = partRects
                    .filter { $0.rect.width > 0 && rect.contains(CGPoint(x: $0.rect.midX, y: $0.rect.midY)) }
                for slice in slices(of: path, for: partsOfLine) {
                    add(slice.path, color: color, opacity: slice.opacity)
                }
            }
        }
        return shapes
    }

    /// Divides a shape between the parts of a line, so it looks like a single one while they appear one after the other.
    private func slices(
        of path: CGPath,
        for parts: [(rect: CGRect, opacity: Double)],
    ) -> [(path: CGPath, opacity: Double)] {
        let parts = parts.sorted { $0.rect.minX < $1.rect.minX }
        // Whatever the app draws outside of the text belongs to the first and the last part.
        let bounds = path.boundingBoxOfPath.insetBy(dx: -1, dy: -1)
        // Edges between two pixels would be visible as lines.
        let edges = [bounds.minX] + parts.dropFirst()
            .map { ($0.rect.minX * contentsScale).rounded() / contentsScale } + [bounds.maxX]
        return zip(parts, zip(edges, edges.dropFirst())).compactMap { part, edge in
            guard edge.0 < edge.1 else { return nil }
            let area = CGRect(x: edge.0, y: bounds.minY, width: edge.1 - edge.0, height: bounds.height)
            return (path.intersection(CGPath(rect: area, transform: nil)), part.opacity)
        }
    }
}

extension UnitHighlight {
    /// The part that is visible already, followed by those that are still appearing.
    ///
    /// Text arrives at the end, so a highlight is only divided for a moment.
    fileprivate func parts(reveals: [Reveal]) -> [(range: NSRange, opacity: Double)] {
        guard let bounds = Range(range) else { return [] }
        var parts: [(range: NSRange, opacity: Double)] = []
        var start = bounds.lowerBound
        for reveal in reveals.sorted(by: { $0.range.lowerBound < $1.range.lowerBound }) {
            let appearing = reveal.range.clamped(to: start ..< bounds.upperBound)
            guard !appearing.isEmpty else { continue }
            if start < appearing.lowerBound {
                parts.append((NSRange(start ..< appearing.lowerBound), 1))
            }
            parts.append((NSRange(appearing), reveal.appearance.opacity))
            start = appearing.upperBound
        }
        if start < bounds.upperBound {
            parts.append((NSRange(start ..< bounds.upperBound), 1))
        }
        return parts
    }
}
#endif
