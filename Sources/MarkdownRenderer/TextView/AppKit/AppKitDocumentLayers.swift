#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore

/// The layers that show the part of a document near the visible area.
///
/// Every unit has its own layer, so new text only draws the unit it belongs to, and scrolling only the units that appear.
@MainActor
final class DocumentLayers {
    // MARK: - Public Properties
    /// Contains all other layers in the coordinate system of the layout.
    let root = CALayer()
    let unitBackgrounds = UnitBackgroundLayers([.area])
    let highlights = HighlightLayers()
    let selectionLayer = CAShapeLayer()
    /// The color of a selection is opaque, and without its lines a selected table would be hard to read.
    let unitLines = UnitBackgroundLayers([.line])

    private(set) var units: [UnitTile.ID: UnitLayer] = [:]
    private(set) var decorations: [DecorationLayer] = []

    var isShowingContent: Bool { !units.isEmpty || !decorations.isEmpty }

    /// The highlighted area, or `nil` without a selection.
    var selectionPath: CGPath? { selectionLayer.path }
    var selectionColor: CGColor? { selectionLayer.fillColor }

    // MARK: - Private Properties
    private let decorationContainer = CALayer()
    private let unitContainer = CALayer()
    /// The layers that cut off wide units and contain their tiles.
    private var clips: [MarkdownSegment.ID: CALayer] = [:]
    private var reusableUnits: [UnitLayer] = []
    private let attachments: AttachmentController
    private var environment: LayerEnvironment?

    // MARK: - Initializers
    init(attachments: AttachmentController) {
        self.attachments = attachments
        let layers = [decorationContainer, unitBackgrounds.root, highlights.root, selectionLayer, unitLines.root, unitContainer]
        layers.forEach(root.addSublayer)
    }

    // MARK: - Methods
    /// Shows the units and decorations that touch an area, and removes all others.
    func show(
        _ layout: DocumentLayout,
        in area: CGRect,
        environment: LayerEnvironment,
        reveals: [Reveal],
        highlights: HighlightList = .empty,
    ) {
        withoutAnimations {
            showUnits(of: layout, in: area, environment: environment, reveals: reveals, highlights: highlights)
            showDecorations(of: layout, in: area, environment: environment, reveals: reveals)
            for backgrounds in [unitBackgrounds, unitLines] {
                if environment != self.environment { backgrounds.setNeedsUpdate() }
                environment.appearance.performAsCurrentDrawingAppearance {
                    backgrounds.show(layout, in: area, reveals: reveals, displayScale: environment.displayScale)
                }
            }
            if environment != self.environment { self.highlights.setNeedsUpdate() }
            environment.appearance.performAsCurrentDrawingAppearance {
                self.highlights.show(
                    highlights,
                    in: layout,
                    area: area,
                    reveals: reveals,
                    displayScale: environment.displayScale,
                )
            }
            self.environment = environment
        }
    }

    private func showUnits(
        of layout: DocumentLayout,
        in area: CGRect,
        environment: LayerEnvironment,
        reveals: [Reveal],
        highlights: HighlightList,
    ) {
        var previous = units
        var previousClips = clips
        units.removeAll(keepingCapacity: true)
        clips.removeAll(keepingCapacity: true)
        var added: [(unit: LayoutUnit, content: any UnitContent, tile: UnitTile)] = []

        func show(_ layer: UnitLayer, _ unit: LayoutUnit, _ content: any UnitContent, _ tile: UnitTile) {
            let clip = clips[unit.id]
            let origin = clip == nil ? unit.documentRect(for: .zero).origin : .zero
            layer.show(
                tile,
                of: unit,
                at: origin,
                content: content,
                environment: environment,
                reveals: reveals,
                highlightColors: highlights.relative(to: unit.segment).textColors,
            )
            let container = clip ?? unitContainer
            if layer.layer.superlayer !== container { container.addSublayer(layer.layer) }
            units[tile.id] = layer
        }
        for unit in layout.units[layout.unitIndices(in: area)] {
            guard let content = unit.content else { continue }
            let clip = ClipArea(unit, drawingBounds: content.drawingBounds, displayScale: environment.displayScale)
            if let clip {
                // Scrolling wide content only moves the layers in it, which is free.
                let layer = previousClips.removeValue(forKey: unit.id) ?? makeClipLayer()
                layer.frame = clip.frame
                layer.bounds = clip.bounds
                clips[unit.id] = layer
            }
            for tile in UnitTile.tiles(of: unit, content: content, clip: clip, in: area) {
                if let layer = previous.removeValue(forKey: tile.id) {
                    show(layer, unit, content, tile)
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
            show(reusableUnits.popLast() ?? UnitLayer(attachments: attachments), unit, content, tile)
        }
        reusableUnits.removeLast(max(0, reusableUnits.count - 8))
        previousClips.values.forEach { $0.removeFromSuperlayer() }
    }

    private func makeClipLayer() -> CALayer {
        let layer = CALayer()
        layer.masksToBounds = true
        unitContainer.addSublayer(layer)
        return layer
    }

    /// Draws the units again that contain certain images or formulas.
    func redraw(_ sources: Set<UnitAttachment.Source>, isNew: Bool = true) {
        for unit in units.values where unit.contains(sources) {
            unit.redraw(isNew: isNew)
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
            guard decoration.frame.maxY >= area.minY, !decoration.kind.isView else { continue }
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
        }
        remove(unused)
        if !added.isEmpty {
            // The header of a code block lies above its background. A `zPosition` would be ignored by views that are drawn into
            // an image.
            decorationContainer.sublayers = decorations
                .sorted { ($0.shape?.kind.level ?? 0) < ($1.shape?.kind.level ?? 0) }
                .map(\.layer)
        }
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
