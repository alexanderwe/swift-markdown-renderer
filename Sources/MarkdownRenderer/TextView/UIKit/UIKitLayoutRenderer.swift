#if canImport(UIKit) && !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import UIKit

/// Shows the visible part of a layout with one layer for every unit.
///
/// Layers keep their pixels as long as they show the same content, wherever it moves. A new layout therefore only draws
/// what looks different, and the memory use depends on the visible area and not on the length of the document.
@MainActor
final class UIKitLayoutRenderer: NSObject, CALayerDelegate {
    // MARK: - Public Properties
    /// Units of more than twice this height or width get several layers, because textures are limited in size.
    static let tileLength: CGFloat = 512

    let layer = CALayer()
    let unitBackgrounds = UnitBackgroundLayers()
    /// The highlights of the app.
    let textHighlights = HighlightLayers()
    /// A selection that the system does not show, and a pressed link.
    let highlights = CALayer()
    /// Contains the text and the markers. The view can move it above a selection.
    let contents = CALayer()
    private(set) var environment = DrawingEnvironment(tint: .tintColor, displayScale: 2)

    /// How often a layer was drawn, for tests.
    private(set) var drawCount = 0

    var visibleLayers: [CALayer] { contentLayers.values.joined().map(\.self) }

    // MARK: - Private Properties
    private let backgrounds = CALayer()
    /// The layers with text and markers. Those with an equal appearance are interchangeable.
    private var contentLayers: [LayerContent.Appearance: [ContentLayer]] = [:]
    /// The layers that cut off wide units and contain their content.
    private var clipLayers: [MarkdownSegment.ID: CALayer] = [:]

    private let attachments: AttachmentController
    private var highlightList = HighlightList.empty
    private var traits = UITraitCollection.current

    // MARK: - Initializers
    init(attachments: AttachmentController) {
        self.attachments = attachments
        super.init()
        environment.drawAttachment = attachments.draw
        layer.delegate = self
        for sublayer in [backgrounds, unitBackgrounds.root, highlights, contents] {
            sublayer.delegate = self
            layer.addSublayer(sublayer)
        }
        layer.insertSublayer(textHighlights.root, below: highlights)
    }

    // MARK: - Methods
    /// Puts the text back on top of the other layers.
    func restoreContents() {
        layer.addSublayer(contents)
    }

    /// Changes the values that only influence drawing, and draws everything again.
    func setEnvironment(tint: UIColor, traits: UITraitCollection) {
        self.traits = traits
        environment.tint = tint
        environment.displayScale = traits.displayScale > 0 ? traits.displayScale : 2
        for layer in contentLayers.values.joined() {
            layer.contentsScale = environment.displayScale
            layer.setNeedsDisplay()
        }
        unitBackgrounds.setNeedsUpdate()
        textHighlights.setNeedsUpdate()
    }

    /// Shows the part of a layout that intersects an area.
    ///
    /// - Parameter reveals: The parts of the document that are still appearing. Units that contain some now or did so the
    ///   last time are drawn again.
    func show(_ layout: DocumentLayout, in area: CGRect, reveals: [Reveal], highlights: HighlightList = .empty) {
        environment.reveals = reveals
        highlightList = highlights
        showClipLayers(of: layout, in: area)
        var unused = contentLayers
        contentLayers = [:]
        var missing: [LayerContent] = []
        for content in units(of: layout, in: area) + labels(of: layout, in: area) {
            if let layer = unused[content.appearance]?.popLast() {
                show(content, in: layer)
            } else {
                missing.append(content)
            }
        }

        var recycled = Array(unused.values.joined())
        for content in missing {
            let layer = recycled.popLast() ?? makeContentLayer()
            layer.setNeedsDisplay()
            show(content, in: layer)
            fadeInIfAppearing(layer)
        }
        recycled.forEach { $0.removeFromSuperlayer() }
        for (id, layer) in clipLayers where layer.sublayers?.isEmpty != false {
            layer.removeFromSuperlayer()
            clipLayers[id] = nil
        }
        fill(backgrounds, with: solidAreas(of: layout, in: area))
        traits.performAsCurrent {
            unitBackgrounds.show(layout, in: area, reveals: reveals, displayScale: environment.displayScale)
            textHighlights.show(
                highlights,
                in: layout,
                area: area,
                reveals: reveals,
                displayScale: environment.displayScale,
            )
        }
    }

    /// Draws the units again that contain certain images or formulas.
    ///
    /// - Parameter isNew: Whether they have just arrived, and not only moved to their next frame.
    func redraw(_ sources: Set<UnitAttachment.Source>, isNew: Bool = true) {
        for layer in contentLayers.values.joined() {
            guard case let .unit(_, content) = layer.content?.source,
                  content.attachments.contains(where: { sources.contains($0.source) })
            else { continue }
            layer.setNeedsDisplay()
            if isNew { fadeInIfAppearing(layer) }
        }
    }

    private func fadeInIfAppearing(_ layer: ContentLayer) {
        // The layer can have shown another image before.
        layer.removeAllAnimations()
        guard case let .unit(segment, content) = layer.content?.source, attachments.isAppearing(segment, content: content)
        else { return }
        layer.fadeIn()
    }

    private func show(_ content: LayerContent, in layer: ContentLayer) {
        let container = content.clip.flatMap { clipLayers[$0] } ?? contents
        if layer.superlayer !== container { container.addSublayer(layer) }
        layer.show(content)
        contentLayers[content.appearance, default: []].append(layer)
    }

    /// Scrolls wide content by moving the layers in it, which is free.
    private func showClipLayers(of layout: DocumentLayout, in area: CGRect) {
        for unit in layout.units[layout.unitIndices(in: area)] {
            guard let content = unit.content,
                  let clip = ClipArea(unit, drawingBounds: content.drawingBounds, displayScale: environment.displayScale)
            else { continue }
            let layer = clipLayers[unit.id] ?? CALayer()
            if layer.superlayer == nil {
                layer.delegate = self
                layer.masksToBounds = true
                contents.addSublayer(layer)
                clipLayers[unit.id] = layer
            }
            layer.frame = clip.frame
            layer.bounds = clip.bounds
        }
    }

    private func makeContentLayer() -> ContentLayer {
        let layer = ContentLayer()
        layer.delegate = self
        layer.anchorPoint = .zero
        layer.contentsScale = environment.displayScale
        layer.contentsFormat = .automatic
        #if os(visionOS)
        layer.wantsDynamicContentScaling = true
        #endif
        return layer
    }

    // MARK: Text and markers
    private func units(of layout: DocumentLayout, in area: CGRect) -> [LayerContent] {
        // Everything inside of the view is shown, and of the units that overflow a little more than what is on screen.
        let left = min(0, area.minX - Self.tileLength / 2)
        let right = max(layout.width, area.maxX + Self.tileLength / 2)
        return layout.units[layout.unitIndices(in: area)].flatMap { unit in
            guard let content = unit.content, unit.segment.textRange.length > 0, !content.drawingBounds.isEmpty
            else { return [LayerContent]() }
            let isRevealing = environment.reveals.contains { reveal in
                Range(unit.segment.textRange).map(reveal.range.overlaps) ?? false
            }
            let highlightColors = highlightList.relative(to: unit.segment).textColors
            let clip = ClipArea(unit, drawingBounds: content.drawingBounds, displayScale: environment.displayScale)
            let origin = clip.map { _ in CGPoint.zero } ?? unit.documentRect(for: .zero).origin
            let parts = clip?.columns(of: content.drawingBounds).map(\.rect) ?? [content.drawingBounds]
            // Units and layers inside of a clip layer have the coordinate system of the content.
            let area = clip.map { area.offsetBy(dx: 0, dy: $0.bounds.minY - $0.frame.minY) } ?? area
            return parts
                .flatMap { tiles(of: $0.offsetBy(dx: origin.x, dy: origin.y).aligned(to: environment.displayScale)) }
                .filter { $0.minY <= area.maxY && $0.maxY >= area.minY }
                // The clip area has already chosen the visible columns.
                .filter { clip != nil || ($0.minX <= right && $0.maxX >= left) }
                .map { frame in
                    LayerContent(
                        source: .unit(unit.segment, content),
                        origin: origin,
                        frame: frame,
                        clip: clip.map { _ in unit.id },
                        codeColors: unit.codeColors,
                        highlightColors: highlightColors,
                        isRevealing: isRevealing,
                    )
                }
        }
    }

    private func tiles(of frame: CGRect) -> [CGRect] {
        func pieces(from start: CGFloat, to end: CGFloat) -> [(start: CGFloat, length: CGFloat)] {
            guard end - start > 2 * Self.tileLength else { return [(start, end - start)] }
            return stride(from: start, to: end, by: Self.tileLength).map { ($0, min(Self.tileLength, end - $0)) }
        }
        return pieces(from: frame.minY, to: frame.maxY).flatMap { row in
            pieces(from: frame.minX, to: frame.maxX).map { column in
                CGRect(x: column.start, y: row.start, width: column.length, height: row.length)
            }
        }
    }

    /// The markers of lists and the languages of code blocks.
    private func labels(of layout: DocumentLayout, in area: CGRect) -> [LayerContent] {
        guard let style = layout.style else { return [] }
        return layout.decorations(in: area).filter(\.kind.needsPixels).map { decoration in
            var appearance = environment.reveals.appearance(ofSegmentAt: decoration.textOffset)
            if case .marker = decoration.kind {} else {
                appearance = MarkdownStreamingAppearance(opacity: appearance.opacity)
            }
            return LayerContent(
                source: .decoration(decoration, style),
                origin: decoration.frame.origin,
                // Glyphs can be a little larger than the space for them.
                frame: decoration.frame.insetBy(dx: -2, dy: -2).aligned(to: environment.displayScale),
                streamingAppearance: appearance,
            )
        }
    }

    // MARK: Areas with a single color
    /// The decorations that need no pixels, so even the background of a very long code block costs nothing.
    private func solidAreas(of layout: DocumentLayout, in area: CGRect) -> [SolidArea] {
        guard let theme = layout.style?.style.theme else { return [] }
        return layout.decorations(in: area).compactMap { decoration in
            guard let solid = decoration.kind.solidArea(theme: theme) else { return nil }
            return SolidArea(
                frame: decoration.frame,
                color: solid.color.map { UIColor($0) } ?? .clear,
                cornerRadius: solid.cornerRadius,
                maskedCorners: solid.maskedCorners,
                border: solid.border,
                opacity: environment.reveals.appearance(ofSegmentAt: decoration.textOffset).opacity,
            )
            .limited(to: area)
        }
    }

    /// Shows colored areas between the backgrounds and the text, such as a pressed link.
    func showHighlights(_ areas: [SolidArea]) {
        fill(highlights, with: areas)
    }

    private func fill(_ container: CALayer, with areas: [SolidArea]) {
        var layers = container.sublayers ?? []
        while layers.count > areas.count {
            layers.removeLast().removeFromSuperlayer()
        }
        while layers.count < areas.count {
            let layer = CALayer()
            layer.delegate = self
            container.addSublayer(layer)
            layers.append(layer)
        }
        for (layer, area) in zip(layers, areas) {
            layer.frame = area.frame
            layer.backgroundColor = area.color.resolvedColor(with: traits).cgColor
            layer.cornerRadius = min(area.cornerRadius, area.frame.width / 2, area.frame.height / 2)
            layer.maskedCorners = area.maskedCorners
            layer.borderWidth = area.border?.width ?? 0
            layer.borderColor = area.border.map { UIColor($0.color).resolvedColor(with: traits).cgColor }
            layer.opacity = Float(area.opacity)
        }
    }

    // MARK: Layer delegate
    func draw(_ layer: CALayer, in context: CGContext) {
        guard let content = (layer as? ContentLayer)?.content else { return }
        drawCount += 1
        context.translateBy(x: content.origin.x - content.frame.minX, y: content.origin.y - content.frame.minY)
        traits.performAsCurrent {
            switch content.source {
            case let .unit(segment, unit):
                let dirtyRect = context.boundingBoxOfClipPath
                unit.draw(
                    in: context,
                    dirtyRect: dirtyRect,
                    environment: environment.relative(
                        to: segment,
                        codeColors: content.codeColors,
                        highlightColors: content.appearance.highlightColors,
                    ),
                )
            case let .decoration(decoration, style):
                context.translateBy(x: -decoration.frame.minX, y: -decoration.frame.minY)
                decoration.draw(in: context, style: style)
            }
        }
    }

    /// Prevents that Core Animation fades or moves the layers when they change.
    func action(for _: CALayer, forKey _: String) -> (any CAAction)? {
        NSNull()
    }
}

/// A rounded rectangle that is shown by a layer without any pixels.
struct SolidArea {
    // MARK: - Public Properties
    var frame: CGRect
    var color: UIColor
    var cornerRadius: CGFloat = 0
    var maskedCorners: CACornerMask = [
        .layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner,
    ]
    var border: MarkdownStroke?
    var opacity: Double = 1

    // MARK: - Methods
    /// Cuts off what is far away from the visible area. Core Animation is not made for layers of any size.
    fileprivate func limited(to area: CGRect) -> SolidArea {
        var result = self
        // The cut edges must not be visible.
        let margin = 2 * min(cornerRadius, frame.width) + (border?.width ?? 0)
        let minY = max(frame.minY, area.minY - margin)
        result.frame.origin.y = minY
        result.frame.size.height = max(0, min(frame.maxY, area.maxY + margin) - minY)
        return result
    }
}

/// What a layer shows and where.
private struct LayerContent {
    enum Source {
        case unit(MarkdownSegment, any UnitContent)
        case decoration(LayoutDecoration, ResolvedStyle)
    }

    /// Everything that determines the pixels of the layer.
    struct Appearance: Hashable {
        /// The marker or the language, or `nil` for a unit.
        let decoration: LayoutDecoration.Kind?
        /// The content of the unit, or the style of the decoration. Both never change, and the layer keeps them alive.
        let object: ObjectIdentifier
        /// The place of an image that stands on its own. One copy of an image can be paused while another one is playing.
        let image: MarkdownSegment.ID?
        let codeColors: CodeColors?
        let highlightColors: [TextColorSpan]
        let isRightToLeft: Bool
        let size: CGSize
        /// The position of the unit or the decoration in the layer.
        let origin: CGPoint
    }

    // MARK: - Public Properties
    let source: Source
    /// The position of the unit or the decoration in the document, or 0 in a clip layer.
    let origin: CGPoint
    /// The frame of the layer in the document. Its edges lie between two pixels, otherwise the text would be blurred.
    let frame: CGRect
    /// The unit whose clip layer contains the layer, if there is one.
    let clip: MarkdownSegment.ID?
    let codeColors: CodeColors?
    /// Whether a part of the text does not have its final appearance yet.
    var isRevealing = false
    /// The appearance of a decoration, which is applied to the whole layer.
    var streamingAppearance = MarkdownStreamingAppearance.identity
    let appearance: Appearance

    // MARK: - Initializers
    init(
        source: Source,
        origin: CGPoint,
        frame: CGRect,
        clip: MarkdownSegment.ID? = nil,
        codeColors: CodeColors? = nil,
        highlightColors: [TextColorSpan] = [],
        isRevealing: Bool = false,
        streamingAppearance: MarkdownStreamingAppearance = .identity,
    ) {
        self.source = source
        self.origin = origin
        self.frame = frame
        self.clip = clip
        self.codeColors = codeColors
        self.isRevealing = isRevealing
        self.streamingAppearance = streamingAppearance
        let image: MarkdownSegment.ID? = if case let .unit(segment, content) = source, segment.textRange.length == 1,
                                            !content.attachments.isEmpty { segment.id } else { nil }
        let (decoration, object, isRightToLeft): (LayoutDecoration.Kind?, ObjectIdentifier, Bool) =
            switch source {
            case let .unit(_, content): (nil, ObjectIdentifier(content), false)
            case let .decoration(decoration, style): (decoration.kind, ObjectIdentifier(style), decoration.isRightToLeft)
            }
        self.appearance = Appearance(
            decoration: decoration,
            object: object,
            image: image,
            codeColors: codeColors,
            highlightColors: highlightColors,
            isRightToLeft: isRightToLeft,
            size: CGSize(width: frame.width.rounded(toPlaces: 3), height: frame.height.rounded(toPlaces: 3)),
            origin: CGPoint(
                x: (origin.x - frame.minX).rounded(toPlaces: 3),
                y: (origin.y - frame.minY).rounded(toPlaces: 3),
            ),
        )
    }
}

private final class ContentLayer: CALayer {
    // MARK: - Public Properties
    private(set) var content: LayerContent?

    // MARK: - Methods
    func show(_ content: LayerContent) {
        if content.isRevealing || self.content?.isRevealing == true {
            setNeedsDisplay()
        }
        self.content = content
        let appearance = content.streamingAppearance
        bounds.size = content.frame.size
        opacity = Float(min(max(appearance.opacity, 0), 1))
        setAffineTransform(CGAffineTransform(scaleX: appearance.scale, y: appearance.scale))
        // The anchor is the top left corner, but the scale refers to the center.
        position = CGPoint(
            x: content.frame.minX + appearance.offset.width + content.frame.width * (1 - appearance.scale) / 2,
            y: content.frame.minY + appearance.offset.height + content.frame.height * (1 - appearance.scale) / 2,
        )
    }
}

extension DocumentLayout {
    fileprivate func decorations(in area: CGRect) -> [LayoutDecoration] {
        decorations.prefix { $0.frame.minY <= area.maxY }.filter { $0.frame.maxY >= area.minY }
    }
}

extension CGRect {
    /// Extends the rectangle to the next edges between two pixels.
    fileprivate func aligned(to scale: CGFloat) -> CGRect {
        let minX = (minX * scale).rounded(.down) / scale
        let minY = (minY * scale).rounded(.down) / scale
        let maxX = (maxX * scale).rounded(.up) / scale
        let maxY = (maxY * scale).rounded(.up) / scale
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}

extension CGFloat {
    /// Removes rounding errors, which grow with the distance from the origin.
    fileprivate func rounded(toPlaces places: Int) -> CGFloat {
        let factor = pow(10, CGFloat(places))
        return (self * factor).rounded() / factor
    }
}
#endif
