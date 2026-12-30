#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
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
        let row: Int
        let column: Int
    }

    // MARK: - Public Properties
    /// Larger units are split, because a layer keeps all of its pixels in memory and the size of a texture is limited.
    static let maximumLength: CGFloat = 1024

    let id: ID
    /// The area in the coordinate system of the content.
    let rect: CGRect

    // MARK: - Methods
    /// The tiles of a unit that touch an area of the document.
    static func tiles(of unit: LayoutUnit, content: any UnitContent, clip: ClipArea?, in area: CGRect) -> [UnitTile] {
        let bounds = content.drawingBounds
        guard !bounds.isEmpty else { return [] }
        let area = area.offsetBy(dx: unit.contentOffset - unit.frame.minX, dy: -unit.frame.minY)
        // Only content that scrolls or overflows can be much wider than the view.
        let columns: [(index: Int, rect: CGRect)] =
            if let clip {
                clip.columns(of: bounds)
            } else if unit.isOverflowing {
                pieces(from: bounds.minX, to: bounds.maxX, between: area.minX, and: area.maxX).map { column in
                    var rect = bounds
                    rect.origin.x += CGFloat(column) * maximumLength
                    rect.size.width = min(maximumLength, bounds.maxX - rect.minX)
                    return (column, rect)
                }
            } else {
                [(0, bounds)]
            }
        return pieces(from: bounds.minY, to: bounds.maxY, between: area.minY, and: area.maxY).flatMap { row in
            columns.map { column, rect in
                let minY = bounds.minY + CGFloat(row) * maximumLength
                return UnitTile(
                    id: ID(unit: unit.id, row: row, column: column),
                    rect: CGRect(x: rect.minX, y: minY, width: rect.width, height: min(maximumLength, bounds.maxY - minY)),
                )
            }
        }
    }

    /// The pieces of a long side that touch a part of it.
    private static func pieces(
        from minimum: CGFloat,
        to maximum: CGFloat,
        between start: CGFloat,
        and end: CGFloat,
    ) -> Range<Int> {
        guard maximum - minimum > maximumLength else { return 0 ..< 1 }
        let first = max(0, ((start - minimum) / maximumLength).rounded(.down))
        let last = ((min(end, maximum - 1) - minimum) / maximumLength).rounded(.down)
        return first <= last ? Int(first) ..< Int(last) + 1 : 0 ..< 0
    }
}

/// Shows a unit. Moving it is free, and it only draws again if its pixels are different.
@MainActor
final class UnitLayer: NSObject {
    // MARK: - Public Properties
    let layer = CALayer()
    /// How often the content was drawn, for tests.
    private(set) var drawingCount = 0

    // MARK: - Private Properties
    private let attachments: AttachmentController
    private var segment: MarkdownSegment?
    private var content: (any UnitContent)?
    private var key: UnitKey?
    private var environment: LayerEnvironment?
    private var codeColors: CodeColors?
    private var highlightColors: [TextColorSpan] = []
    private var reveals: [Reveal] = []

    // MARK: - Initializers
    init(attachments: AttachmentController) {
        self.attachments = attachments
        super.init()
        layer.anchorPoint = .zero
        layer.delegate = self
    }

    // MARK: - Methods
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
        highlightColors: [TextColorSpan],
    ) {
        let isUnchanged = self.environment == environment && layer.bounds == tile.rect
            // Most units share their content with the previous layout, which is much faster to compare than the keys.
            && (self.content === content || key == unit.key) && codeColors == unit.codeColors
            && self.highlightColors == highlightColors
        segment = unit.segment
        self.content = content
        codeColors = unit.codeColors
        self.highlightColors = highlightColors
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
        fadeInIfAppearing()
    }

    /// Draws the same content again, because an image or a formula in it has other pixels.
    ///
    /// - Parameter isNew: Whether it has just arrived, and not only moved to its next frame.
    func redraw(isNew: Bool) {
        layer.setNeedsDisplay()
        if isNew { fadeInIfAppearing() }
    }

    private func fadeInIfAppearing() {
        guard let segment, let content, attachments.isAppearing(segment, content: content) else { return }
        layer.fadeIn()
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
        layer.removeAllAnimations()
        layer.contents = nil
        segment = nil
        content = nil
        key = nil
        environment = nil
        codeColors = nil
        highlightColors = []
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
            highlightColors: highlightColors,
            segment: segment?.id,
            drawAttachment: attachments.draw,
        )
        context.draw(with: environment.appearance) {
            content.draw(in: context, dirtyRect: layer.bounds, environment: drawing)
        }
    }

    /// Prevents that Core Animation blends the previous pixels with the new ones.
    ///
    /// It would stretch them to the new size, so a line that grows while a message is received would wobble. Turning off the
    /// actions of a transaction is not enough, because a layer is drawn when that transaction is already over.
    func action(for _: CALayer, forKey _: String) -> (any CAAction)? {
        NSNull()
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

    // MARK: - Public Properties
    let layer = CALayer()
    private(set) var shape: Shape?

    // MARK: - Private Properties
    private var environment: LayerEnvironment?
    private var style: ResolvedStyle?

    // MARK: - Initializers
    override init() {
        super.init()
        layer.delegate = self
    }

    // MARK: - Methods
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

    /// Prevents that Core Animation blends a marker with the one the layer has shown before.
    func action(for _: CALayer, forKey _: String) -> (any CAAction)? {
        NSNull()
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
