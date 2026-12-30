#if !os(watchOS)
import CoreGraphics
import MarkdownRendererCore
import QuartzCore

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The layers with the backgrounds of units, such as the cells of tables. They belong below the highlight of a selection.
///
/// Shapes need no memory for pixels, so a table can be large, and changing its colors does not draw its text again.
@MainActor
final class UnitBackgroundLayers {
    // MARK: - Public Properties
    /// Contains all other layers in the coordinate system of the layout.
    let root = CALayer()
    private(set) var layers: [MarkdownSegment.ID: UnitBackgroundLayer] = [:]

    // MARK: - Private Properties
    private let kinds: Set<BackgroundShape.Kind>

    // MARK: - Initializers
    /// - Parameter kinds: The shapes to show. The highlight of a selection can be between the areas and the lines.
    init(_ kinds: Set<BackgroundShape.Kind> = [.area, .line]) {
        self.kinds = kinds
    }

    // MARK: - Methods
    /// Shows the backgrounds of the units that touch an area.
    ///
    /// Has to be called with the current appearance or trait collection, because it decides about the colors.
    func show(_ layout: DocumentLayout, in area: CGRect, reveals: [Reveal], displayScale: CGFloat) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        var unused = layers
        layers.removeAll(keepingCapacity: true)
        for unit in layout.units[layout.unitIndices(in: area)] {
            guard let content = unit.content else { continue }
            let reveals = reveals.relative(to: unit.segment)
            let shapes = content.background(reveals: reveals, displayScale: displayScale).filter { kinds.contains($0.kind) }
            guard !shapes.isEmpty else { continue }
            let layer = unused.removeValue(forKey: unit.id) ?? UnitBackgroundLayer()
            layer.show(shapes, of: unit, content: content, isRevealing: !reveals.isEmpty, displayScale: displayScale)
            layers[unit.id] = layer
            if layer.superlayer == nil { root.addSublayer(layer) }
        }
        unused.values.forEach { $0.removeFromSuperlayer() }
    }

    /// Resolves all colors again for the next time.
    func setNeedsUpdate() {
        layers.values.forEach { $0.content = nil }
    }
}

final class UnitBackgroundLayer: CALayer {
    // MARK: - Private Properties
    /// The content the shapes belong to, or `nil` if they are outdated.
    fileprivate var content: (any UnitContent)?

    // MARK: - Methods
    fileprivate func show(
        _ shapes: [BackgroundShape],
        of unit: LayoutUnit,
        content: any UnitContent,
        isRevealing: Bool,
        displayScale: CGFloat,
    ) {
        /// Lines are only sharp if the layer starts at a pixel.
        func aligned(_ value: CGFloat) -> CGFloat { (value * displayScale).rounded() / displayScale }
        anchorPoint = .zero
        position = CGPoint(x: aligned(unit.frame.minX), y: aligned(unit.frame.minY))
        bounds = CGRect(origin: CGPoint(x: aligned(unit.contentOffset), y: 0), size: unit.frame.size)
        masksToBounds = unit.isClipped

        guard self.content !== content || contentsScale != displayScale else { return }
        // Shapes that are still appearing are different for every frame.
        self.content = isRevealing ? nil : content
        contentsScale = displayScale
        var layers = sublayers as? [CAShapeLayer] ?? []
        while layers.count > shapes.count {
            layers.removeLast().removeFromSuperlayer()
        }
        while layers.count < shapes.count {
            let layer = CAShapeLayer()
            layer.fillRule = .evenOdd
            addSublayer(layer)
            layers.append(layer)
        }
        for (layer, shape) in zip(layers, shapes) {
            layer.contentsScale = displayScale
            layer.path = shape.path
            layer.fillColor = shape.color.cgColor
            layer.opacity = Float(shape.opacity)
        }
    }
}
#endif
