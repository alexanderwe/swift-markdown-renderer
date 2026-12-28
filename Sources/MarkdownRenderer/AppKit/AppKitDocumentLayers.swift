#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownCore

/// The layers that show the part of a document near the visible area.
///
/// Every unit has its own layer, so new text only draws the unit it belongs to, and scrolling only the units that appear.
@MainActor
final class DocumentLayers {
    /// Contains all other layers in the coordinate system of the layout.
    let root = CALayer()
    private let decorationContainer = CALayer()
    let unitBackgrounds = UnitBackgroundLayers([.area])
    private let selectionLayer = CAShapeLayer()
    /// The color of a selection is opaque, and without its lines a selected table would be hard to read.
    let unitLines = UnitBackgroundLayers([.line])
    private let unitContainer = CALayer()

    private(set) var units: [UnitTile.ID: UnitLayer] = [:]
    private(set) var decorations: [DecorationLayer] = []
    private var reusableUnits: [UnitLayer] = []
    private let attachments: AttachmentController
    private var environment: LayerEnvironment?

    init(attachments: AttachmentController) {
        self.attachments = attachments
        for layer in [decorationContainer, unitBackgrounds.root, selectionLayer, unitLines.root, unitContainer] {
            root.addSublayer(layer)
        }
    }

    var isShowingContent: Bool { !units.isEmpty || !decorations.isEmpty }

    /// Shows the units and decorations that touch an area, and removes all others.
    func show(_ layout: DocumentLayout, in area: CGRect, environment: LayerEnvironment, reveals: [Reveal]) {
        withoutAnimations {
            showUnits(of: layout, in: area, environment: environment, reveals: reveals)
            showDecorations(of: layout, in: area, environment: environment, reveals: reveals)
            for backgrounds in [unitBackgrounds, unitLines] {
                if environment != self.environment { backgrounds.setNeedsUpdate() }
                environment.appearance.performAsCurrentDrawingAppearance {
                    backgrounds.show(layout, in: area, reveals: reveals, displayScale: environment.displayScale)
                }
            }
            self.environment = environment
        }
    }

    private func showUnits(of layout: DocumentLayout, in area: CGRect, environment: LayerEnvironment, reveals: [Reveal]) {
        var previous = units
        units.removeAll(keepingCapacity: true)
        var added: [(unit: LayoutUnit, content: any UnitContent, tile: UnitTile)] = []
        for unit in layout.units[layout.unitIndices(in: area)] {
            guard let content = unit.content else { continue }
            for tile in UnitTile.tiles(of: unit, content: content, in: area) {
                if let layer = previous.removeValue(forKey: tile.id) {
                    layer.show(tile, of: unit, content: content, environment: environment, reveals: reveals)
                    units[tile.id] = layer
                } else {
                    added.append((unit, content, tile))
                }
            }
        }
        for layer in previous.values {
            layer.prepareForReuse()
            reusableUnits.append(layer)
        }
        for (unit, content, tile) in added {
            let layer = reusableUnits.popLast() ?? UnitLayer(attachments: attachments)
            layer.show(tile, of: unit, content: content, environment: environment, reveals: reveals)
            units[tile.id] = layer
            unitContainer.addSublayer(layer.layer)
        }
        reusableUnits.removeLast(max(0, reusableUnits.count - 8))
    }

    /// Draws the units again that contain certain images or formulas.
    func redraw(_ sources: Set<UnitAttachment.Source>) {
        for unit in units.values where unit.contains(sources) {
            unit.layer.setNeedsDisplay()
        }
    }

    private func showDecorations(
        of layout: DocumentLayout,
        in area: CGRect,
        environment: LayerEnvironment,
        reveals: [Reveal],
    ) {
        var available = Dictionary(grouping: decorations, by: \.shape)
        var unused: [DecorationLayer] = []
        decorations.removeAll(keepingCapacity: true)
        guard let style = layout.style else { return remove(available.values.joined()) }

        var added: [(decoration: LayoutDecoration, frame: CGRect, shape: DecorationLayer.Shape)] = []
        func show(_ layer: DecorationLayer, _ decoration: LayoutDecoration, _ frame: CGRect, _ shape: DecorationLayer.Shape) {
            layer.show(shape, frame: frame, style: style, environment: environment)
            layer.show(reveals.appearance(ofSegmentAt: decoration.textOffset))
            decorations.append(layer)
        }
        for decoration in layout.decorations {
            guard decoration.frame.minY <= area.maxY else { break }
            guard decoration.frame.maxY >= area.minY else { continue }
            let (frame, shape) = DecorationLayer.shape(of: decoration, displayScale: environment.displayScale)
            if let layer = available[shape]?.popLast() {
                show(layer, decoration, frame, shape)
            } else {
                added.append((decoration, frame, shape))
            }
        }
        unused = Array(available.values.joined())
        for (decoration, frame, shape) in added {
            let layer = unused.popLast() ?? DecorationLayer()
            show(layer, decoration, frame, shape)
            if layer.layer.superlayer == nil {
                decorationContainer.addSublayer(layer.layer)
            }
        }
        remove(unused)
    }

    private func remove(_ layers: some Sequence<DecorationLayer>) {
        for layer in layers {
            layer.layer.removeFromSuperlayer()
        }
    }

    /// Highlights areas behind the text.
    func showSelection(_ rects: [CGRect], color: NSColor, environment: LayerEnvironment) {
        guard !rects.isEmpty || selectionLayer.path != nil else { return }
        withoutAnimations {
            let path = CGMutablePath()
            for rect in rects {
                path.addRect(rect.aligned(to: environment.displayScale))
            }
            selectionLayer.path = rects.isEmpty ? nil : path
            selectionLayer.contentsScale = environment.displayScale
            environment.appearance.performAsCurrentDrawingAppearance {
                selectionLayer.fillColor = color.cgColor
            }
        }
    }

    /// The highlighted area, or `nil` without a selection.
    var selectionPath: CGPath? { selectionLayer.path }
    var selectionColor: CGColor? { selectionLayer.fillColor }

    private func withoutAnimations(_ body: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        body()
        CATransaction.commit()
    }
}

extension CGRect {
    /// The rectangle with its edges between pixels, so that adjacent ones neither overlap nor leave a gap.
    fileprivate func aligned(to scale: CGFloat) -> CGRect {
        let minX = (minX * scale).rounded() / scale
        let minY = (minY * scale).rounded() / scale
        return CGRect(
            x: minX,
            y: minY,
            width: (maxX * scale).rounded() / scale - minX,
            height: (maxY * scale).rounded() / scale - minY,
        )
    }
}
#endif
