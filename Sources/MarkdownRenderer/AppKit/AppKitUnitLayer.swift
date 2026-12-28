#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownCore
import SwiftUI

/// Everything apart from the content that influences the pixels of a layer.
struct LayerEnvironment: Equatable {
    var appearance: NSAppearance
    var tint: NSColor
    var displayScale: CGFloat
    /// Differs after the user chose another accent color, because a dynamic color stays equal to itself.
    var colorGeneration = 0
}

/// A piece of a unit that gets a layer of its own.
struct UnitTile {
    struct ID: Hashable {
        let unit: MarkdownSegment.ID
        let index: Int
        /// The part of wide content.
        var column = 0
    }

    /// Higher units are split, because a layer keeps all of its pixels in memory and the size of a texture is limited.
    static let maximumHeight: CGFloat = 1024

    let id: ID
    /// The area in the coordinate system of the content.
    let rect: CGRect

    /// The tiles of a unit that touch an area of the document.
    static func tiles(of unit: LayoutUnit, content: any UnitContent, clip: ClipArea?, in area: CGRect) -> [UnitTile] {
        let bounds = content.drawingBounds
        guard !bounds.isEmpty else { return [] }
        let columns = clip?.columns(of: bounds) ?? [(0, bounds)]
        guard bounds.height > maximumHeight else {
            return columns.map { UnitTile(id: ID(unit: unit.id, index: 0, column: $0.index), rect: $0.rect) }
        }
        let first = max(0, ((area.minY - unit.frame.minY - bounds.minY) / maximumHeight).rounded(.down))
        let last = ((min(area.maxY - unit.frame.minY, bounds.maxY - 1) - bounds.minY) / maximumHeight).rounded(.down)
        guard first <= last else { return [] }
        return (Int(first) ... Int(last)).flatMap { index in
            let minY = bounds.minY + CGFloat(index) * maximumHeight
            let height = min(maximumHeight, bounds.maxY - minY)
            return columns.map { column, rect in
                UnitTile(
                    id: ID(unit: unit.id, index: index, column: column),
                    rect: CGRect(x: rect.minX, y: minY, width: rect.width, height: height),
                )
            }
        }
    }
}

/// Shows a unit. Moving it is free, and it only draws again if its pixels are different.
@MainActor
final class UnitLayer: NSObject {
    let layer = CALayer()
    /// How often the content was drawn, for tests.
    private(set) var drawingCount = 0

    private let attachments: AttachmentController
    private var content: (any UnitContent)?
    private var key: UnitKey?
    private var environment: LayerEnvironment?
    private var codeColors: CodeColors?
    private var reveals: [Reveal] = []

    init(attachments: AttachmentController) {
        self.attachments = attachments
        super.init()
        layer.anchorPoint = .zero
        layer.delegate = self
    }

    func contains(_ sources: Set<UnitAttachment.Source>) -> Bool {
        content?.attachments.contains { sources.contains($0.source) } ?? false
    }

    /// - Parameter origin: The position of the unit in the layer around it.
    func show(
        _ tile: UnitTile,
        of unit: LayoutUnit,
        at origin: CGPoint,
        content: any UnitContent,
        environment: LayerEnvironment,
        reveals: [Reveal],
    ) {
        let isUnchanged = self.environment == environment && layer.bounds == tile.rect
            // Most units share their content with the previous layout, which is much faster to compare than the keys.
            && (self.content === content || key == unit.key) && codeColors == unit.codeColors
        self.content = content
        codeColors = unit.codeColors
        key = unit.key
        let scale = environment.displayScale
        // Text is only sharp if its layer starts at a pixel.
        layer.position = CGPoint(
            x: ((origin.x + tile.rect.minX) * scale).rounded() / scale,
            y: ((origin.y + tile.rect.minY) * scale).rounded() / scale,
        )
        show(reveals.relative(to: unit.segment))
        guard !isUnchanged else { return }
        self.environment = environment
        layer.contentsScale = scale
        layer.bounds = tile.rect
        layer.setNeedsDisplay()
    }

    private func show(_ reveals: [Reveal]) {
        // The final appearance has to be drawn as well.
        if !reveals.isEmpty || !self.reveals.isEmpty {
            layer.setNeedsDisplay()
        }
        self.reveals = reveals
    }

    /// Releases the pixels, so that the layer can wait for another unit.
    func prepareForReuse() {
        layer.removeFromSuperlayer()
        layer.contents = nil
        content = nil
        key = nil
        environment = nil
        codeColors = nil
        reveals = []
    }
}

extension UnitLayer: CALayerDelegate {
    func draw(_ layer: CALayer, in context: CGContext) {
        guard let content, let environment else { return }
        drawingCount += 1
        let drawing = DrawingEnvironment(
            tint: environment.tint,
            displayScale: environment.displayScale,
            reveals: reveals,
            codeColors: codeColors,
            drawAttachment: attachments.draw,
        )
        context.draw(with: environment.appearance) {
            content.draw(in: context, dirtyRect: layer.bounds, environment: drawing)
        }
    }
}

/// Shows a decoration. All layers with an equal ``Shape`` are interchangeable, so the same bullets are never drawn twice.
@MainActor
final class DecorationLayer: NSObject {
    struct Shape: Hashable {
        let kind: LayoutDecoration.Kind
        let isRightToLeft: Bool
        /// The frame relative to the layer.
        let frame: CGRect
    }

    let layer = CALayer()
    private(set) var shape: Shape?
    private var environment: LayerEnvironment?
    private var style: ResolvedStyle?

    override init() {
        super.init()
        layer.delegate = self
    }

    /// The frame of the layer that shows a decoration, and what it shows.
    static func shape(of decoration: LayoutDecoration, displayScale: CGFloat) -> (frame: CGRect, shape: Shape) {
        var frame = decoration.frame
        if decoration.kind.needsPixels {
            // Digits can extend beyond the frame, and only a layer that starts at a pixel is sharp.
            let area = frame.insetBy(dx: -2, dy: -2)
            let minX = (area.minX * displayScale).rounded(.down) / displayScale
            let minY = (area.minY * displayScale).rounded(.down) / displayScale
            frame = CGRect(x: minX, y: minY, width: area.width.rounded(.up) + 1, height: area.height.rounded(.up) + 1)
        }
        return (frame, Shape(
            kind: decoration.kind,
            isRightToLeft: decoration.isRightToLeft,
            frame: decoration.frame.offsetBy(dx: -frame.minX, dy: -frame.minY),
        ))
    }

    func show(_ shape: Shape, frame: CGRect, style: ResolvedStyle, environment: LayerEnvironment) {
        layer.transform = CATransform3DIdentity
        layer.frame = frame
        guard self.shape != shape || self.style !== style || self.environment != environment else { return }
        (self.shape, self.style, self.environment) = (shape, style, environment)
        layer.contentsScale = environment.displayScale
        // The layers are used again in any order.
        layer.zPosition = CGFloat(shape.kind.level)
        if let area = shape.kind.solidArea(theme: style.style.theme) {
            // A bar can be as high as the document. A plain color needs no memory, whatever its size is.
            environment.appearance.performAsCurrentDrawingAppearance {
                layer.backgroundColor = area.color.map { NSColor($0).cgColor }
                layer.borderColor = area.border.map { NSColor($0.color).cgColor }
            }
            layer.borderWidth = area.border?.width ?? 0
            layer.cornerRadius = min(area.cornerRadius, frame.width / 2, frame.height / 2)
            layer.maskedCorners = area.maskedCorners
            layer.contents = nil
        } else {
            layer.backgroundColor = nil
            layer.borderWidth = 0
            layer.cornerRadius = 0
            layer.setNeedsDisplay()
        }
    }

    /// The decoration does not have to be drawn again for an animation.
    func show(_ appearance: MarkdownStreamingAppearance) {
        layer.opacity = Float(min(max(appearance.opacity, 0), 1))
        guard case .marker = shape?.kind else { return }
        let translation = CATransform3DMakeTranslation(appearance.offset.width, appearance.offset.height, 0)
        layer.transform = CATransform3DScale(translation, appearance.scale, appearance.scale, 1)
    }
}

extension DecorationLayer: CALayerDelegate {
    func draw(_: CALayer, in context: CGContext) {
        guard let shape, let environment, let style, shape.kind.needsPixels else { return }
        let decoration = LayoutDecoration(
            kind: shape.kind,
            frame: shape.frame,
            textOffset: 0,
            isRightToLeft: shape.isRightToLeft,
        )
        context.draw(with: environment.appearance) {
            decoration.draw(in: context, style: style)
        }
    }
}

@MainActor
extension CGContext {
    /// Prepares the context for code that expects AppKit to have set it up.
    fileprivate func draw(with appearance: NSAppearance, _ body: () -> Void) {
        let previous = NSGraphicsContext.current
        NSGraphicsContext.current = NSGraphicsContext(cgContext: self, flipped: true)
        appearance.performAsCurrentDrawingAppearance(body)
        NSGraphicsContext.current = previous
    }
}
#endif
