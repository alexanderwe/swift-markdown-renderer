#if !os(watchOS)
import CoreGraphics
import Foundation
import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Text laid out by its own small TextKit 2 stack.
///
/// TextKit also draws it, except for code with colors, which ``ColoredCode`` draws.
///
/// The viewport mode of TextKit 2 estimates heights far too low for scrolling, so every segment is laid out completely.
///
/// `@unchecked Sendable`: The TextKit objects are created in the initializer, where no other thread knows them yet, and
/// are only used on the main actor afterwards. All properties without isolation are immutable values.
final class TextUnitContent: UnitContent, @unchecked Sendable {
    /// Colors that are not a part of the text, so units can be shared by views with different tints and highlights, and nothing
    /// has to be laid out again.
    private struct Colors: Equatable {
        /// Replaces the color of the text that has none of its own.
        var text: PlatformColor?
        /// The color of links, or `nil` without any.
        var tint: PlatformColor?
        var highlights: [TextColorSpan] = []
    }

    // MARK: - Public Properties
    let size: CGSize
    let firstBaseline: CGFloat
    let drawingBounds: CGRect
    let reusableWidths: ClosedRange<CGFloat>
    let attachments: [UnitAttachment]

    /// The text with its attributes, for example to copy it.
    let text: ComposedText
    let codeBackgrounds: [CodeBackground]

    var isEmpty: Bool { text.string.length == 0 }

    // MARK: - Private Properties
    private let emptyLineRect: CGRect
    private let boxes: [AttachmentBox]
    private let lines: [TextLine]

    private let contentStorage = NSTextContentStorage()
    private let layoutManager = NSTextLayoutManager()

    /// The colors the text was last drawn with.
    @MainActor private var colors = Colors()
    /// The lines of code while they are drawn for every frame, because they are still appearing.
    @MainActor private var coloredCode: ColoredCode?

    @MainActor private var geometry: TextGeometry {
        TextGeometry(contentStorage: contentStorage, layoutManager: layoutManager)
    }

    // MARK: - Initializers
    /// - Parameter width: The available width, or `nil` if lines never wrap.
    init(_ text: ComposedText, width: CGFloat?) {
        self.text = text
        let string = text.string

        // 0 means unlimited.
        let container = NSTextContainer(size: CGSize(width: width ?? 0, height: 0))
        container.lineFragmentPadding = 0
        layoutManager.textContainer = container
        contentStorage.addTextLayoutManager(layoutManager)
        if string.containsAttachments(in: NSRange(location: 0, length: string.length)) {
            contentStorage.textStorage = SharedTextStorage(sharing: string)
        } else {
            contentStorage.textStorage?.setAttributedString(string)
        }
        layoutManager.ensureLayout(for: contentStorage.documentRange)

        let usage = layoutManager.usageBoundsForTextContainer
        let isEmpty = string.length == 0
        self.lines = TextLine.lines(
            in: layoutManager,
            storage: contentStorage,
            equalHeight: text.hasEqualLineHeights ? text.emptyLineHeight : nil,
        )
        // The line of an empty text has the default font of the system.
        self.firstBaseline = text.firstBaseline ?? (isEmpty ? text.emptyLineHeight * 0.8 : lines.first?.baseline ?? 0)

        let height =
            if text.hasEqualLineHeights {
                // TextKit makes empty lines at the end too low.
                CGFloat(max(1, lines.count)) * text.emptyLineHeight
            } else {
                isEmpty ? text.emptyLineHeight : usage.height
            }
        // Whole numbers keep the units below on pixel boundaries at every display scale.
        self.size = CGSize(
            width: isEmpty ? 0 : max(usage.width, Self.indentedWidth(of: string, lines: lines, limit: width)).rounded(.up),
            height: height.rounded(.up),
        )
        self.emptyLineRect = CGRect(
            x: text.isRightToLeft ? width ?? 0 : 0,
            y: 0,
            width: 0,
            height: text.emptyLineHeight,
        )

        let geometry = TextGeometry(contentStorage: contentStorage, layoutManager: layoutManager)
        (self.attachments, self.boxes) = Self.attachments(in: string, geometry: geometry)
        self.codeBackgrounds = text.codeSpans.flatMap { [lines] span in
            CodeBackground.backgrounds(for: span, isRightToLeft: text.isRightToLeft, geometry: geometry, lines: lines)
        }

        // Slanted glyphs and accents can extend beyond the lines.
        let overhang = (text.emptyLineHeight * 0.4).rounded(.up)
        // Left-aligned text needs no space on the right. It can have been measured with an infinite width, and a layer of that
        // size would stay empty.
        let drawnWidth = text.isLeftAligned ? size.width : max(size.width, width ?? 0)
        self.drawingBounds = codeBackgrounds
            .reduce(CGRect(origin: .zero, size: CGSize(width: drawnWidth, height: size.height))) {
                $0.union($1.rect)
            }
            .insetBy(dx: -overhang, dy: -overhang)
            .integral

        if let width {
            if text.isLeftAligned, attachments.isEmpty {
                // Every line still fits into this width, and a single line does not care about additional space.
                self.reusableWidths = min(size.width, width) ... (lines.count <= 1 ? .infinity : width)
            } else {
                self.reusableWidths = width ... width
            }
        } else {
            self.reusableWidths = 0 ... .infinity
        }
    }

    // MARK: - Methods
    /// The width of the lines that are indented because they start with code, including the indentation.
    ///
    /// TextKit leaves the indentation out of its usage bounds. The text would wrap if it only got the space of these.
    private static func indentedWidth(of string: NSAttributedString, lines: [TextLine], limit: CGFloat?) -> CGFloat {
        let style = string.attribute(.paragraphStyle, at: 0, effectiveRange: nil) as? NSParagraphStyle
        guard let indentation = style?.firstLineHeadIndent, indentation > 0 else { return 0 }
        let width = lines.filter(\.isFirstInParagraph).map(\.frame.width).max() ?? 0
        // A line that wraps can end with a space outside of the available width.
        return min(width + indentation, limit ?? .infinity)
    }

    private static func attachments(
        in string: NSAttributedString,
        geometry: TextGeometry,
    ) -> ([UnitAttachment], [AttachmentBox]) {
        var attachments: [UnitAttachment] = []
        var boxes: [AttachmentBox] = []
        string.enumerateAttribute(.attachment, in: NSRange(location: 0, length: string.length)) { value, range, _ in
            guard let box = value as? AttachmentBox else { return }
            attachments.append(UnitAttachment(
                source: box.source,
                label: box.label,
                offset: range.location,
                frame: geometry.attachmentFrame(at: range.location),
                isPlaceholder: box.placeholder != nil || box.metrics.isLoading,
                cornerRadius: box.cornerRadius,
            ))
            boxes.append(box)
        }
        return (attachments, boxes)
    }

    // MARK: Drawing
    @MainActor
    func draw(in context: CGContext, dirtyRect: CGRect, environment: DrawingEnvironment) {
        if let color = text.codeBackground {
            for background in codeBackgrounds where background.rect.intersects(dirtyRect) {
                context.saveGState()
                // The code can consist of several parts. The background belongs to the first one, but keeps its size.
                var appearance = environment.reveals.appearance(at: background.textOffset)
                appearance.scale = 1
                appearance.apply(to: context, center: .zero)
                context.setFillColor(color.cgColor)
                context.addPath(background.path)
                context.fillPath()
                context.restoreGState()
            }
        }
        var code = coloredCode(for: environment)
        if code == nil {
            apply(Colors(
                text: environment.codeColors?.base ?? environment.textColor,
                tint: text.tintedRanges.isEmpty ? nil : environment.tint,
                highlights: environment.highlightColors,
            ))
        }
        defer { coloredCode = environment.reveals.isEmpty ? nil : code }

        // Glyphs can be larger than their line.
        let visible = dirtyRect.insetBy(dx: 0, dy: -text.emptyLineHeight)
        for line in lines[lines.partitioningIndex { $0.frame.maxY >= visible.minY }...] {
            guard line.frame.minY <= visible.maxY else { break }
            drawRevealed(line, in: context, reveals: environment.reveals, displayScale: environment.displayScale) {
                if code?.draw(line, in: context) == true { return }
                line.fragment.draw(at: line.frame.origin, in: context)
                for (attachment, box) in zip(attachments, boxes)
                    where NSLocationInRange(attachment.offset, line.range) && attachment.frame.intersects(dirtyRect)
                {
                    draw(attachment, box: box, in: context, environment: environment)
                }
            }
        }
    }

    /// Draws the parts of a line that are still appearing one by one.
    ///
    /// - Parameter draw: Draws the whole line.
    @MainActor
    private func drawRevealed(
        _ line: TextLine,
        in context: CGContext,
        reveals: [Reveal],
        displayScale: CGFloat,
        draw: () -> Void,
    ) {
        guard let range = Range(line.range) else { return }
        let reveals = reveals.filter { $0.range.overlaps(range) }
        guard let first = reveals.first else { return draw() }

        func drawPart(from minX: CGFloat, to maxX: CGFloat, appearance: MarkdownStreamingAppearance, center: CGFloat) {
            guard appearance.opacity > 0, maxX > minX else { return }
            context.saveGState()
            appearance.apply(to: context, center: CGPoint(x: center, y: line.frame.midY))
            // Accents can be higher than the line, so the height is not limited to it.
            context.clip(to: CGRect(
                x: minX,
                y: line.frame.minY - text.emptyLineHeight,
                width: maxX - minX,
                height: line.frame.height + 2 * text.emptyLineHeight,
            ))
            draw()
            context.restoreGState()
        }

        let (left, right) = (drawingBounds.minX - text.emptyLineHeight, drawingBounds.maxX + text.emptyLineHeight)
        if first.range.lowerBound <= range.lowerBound, first.range.upperBound >= range.upperBound {
            // This is common, and the positions of the characters are not needed.
            return drawPart(from: left, to: right, appearance: first.appearance, center: line.frame.midX)
        }

        let scale = max(1, displayScale)
        let parts = reveals.flatMap { reveal in
            textRects(for: NSRange(reveal.range.clamped(to: range))).filter { $0.width > 0 }.map { rect in
                // Edges between pixels would leave a visible seam.
                (minX: (rect.minX * scale).rounded() / scale, maxX: (rect.maxX * scale).rounded() / scale, reveal.appearance)
            }
        }.sorted { $0.minX < $1.minX }

        // Slanted glyphs extend beyond the first and the last character.
        let lineRects = textRects(for: line.range)
        let lineMinX = lineRects.map(\.minX).min() ?? left
        let lineMaxX = lineRects.map(\.maxX).max() ?? right
        var x = left
        for part in parts {
            let minX = part.minX <= lineMinX + 0.5 ? left : max(x, part.minX)
            let maxX = part.maxX >= lineMaxX - 0.5 ? right : part.maxX
            drawPart(from: x, to: minX, appearance: .identity, center: line.frame.midX)
            drawPart(from: minX, to: maxX, appearance: part.2, center: (part.minX + part.maxX) / 2)
            x = max(x, maxX)
        }
        drawPart(from: x, to: right, appearance: .identity, center: line.frame.midX)
    }

    @MainActor
    private func apply(_ colors: Colors) {
        let previous = self.colors
        guard colors != previous else { return }
        self.colors = colors
        let hadHighlights = !previous.highlights.isEmpty
        if hadHighlights {
            // A highlight also replaces colors that the others would not set again.
            layoutManager.setRenderingAttributes([:], for: contentStorage.documentRange)
        }
        if hadHighlights || colors.text != previous.text {
            let string = text.string
            string.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: string.length)) { value, range, _ in
                if isNormalColor(value) { setColor(colors.text, of: range) }
            }
        }
        for range in text.tintedRanges {
            setColor(colors.tint, of: range)
        }
        for span in colors.highlights {
            setColor(span.color, of: span.range)
        }
    }

    /// The lines of code in their colors, or `nil` for text without any tokens.
    @MainActor
    private func coloredCode(for environment: DrawingEnvironment) -> ColoredCode? {
        guard let codeColors = environment.codeColors, !codeColors.tokens.isEmpty,
              let base = codeColors.base ?? environment.textColor ?? text.color else { return nil }
        let colors = ColoredCode.Colors(
            codeColors,
            base: base,
            highlights: environment.highlightColors,
        )
        if let coloredCode, coloredCode.colors == colors { return coloredCode }
        return ColoredCode(text.string, colors: colors)
    }

    /// - Parameter color: The color, or `nil` for the one in the text.
    @MainActor
    private func setColor(_ color: PlatformColor?, of range: NSRange) {
        guard let textRange = geometry.textRange(range) else { return }
        layoutManager.setRenderingAttributes(color.map { [.foregroundColor: $0] } ?? [:], for: textRange)
    }

    private func isNormalColor(_ color: Any?) -> Bool {
        guard let color = color as? PlatformColor else { return false }
        return color == text.color
    }

    @MainActor
    private func draw(
        _ attachment: UnitAttachment,
        box: AttachmentBox,
        in context: CGContext,
        environment: DrawingEnvironment,
    ) {
        let isTinted = text.tintedRanges.contains { NSLocationInRange(attachment.offset, $0) }
        let ownColor = text.string.attribute(.foregroundColor, at: attachment.offset, effectiveRange: nil) as? PlatformColor
        let color = isNormalColor(ownColor) ? environment.textColor ?? ownColor : ownColor
        let highlight = environment.highlightColors.last { NSLocationInRange(attachment.offset, $0.range) }
        let drawing = AttachmentDrawing(
            attachment: attachment,
            segment: environment.segment,
            context: context,
            frame: attachment.frame,
            textColor: highlight?.color ?? (isTinted ? environment.tint : color ?? .black),
            displayScale: environment.displayScale,
        )
        context.saveGState()
        defer { context.restoreGState() }
        if !attachment.isPlaceholder, environment.drawAttachment?(drawing) == true { return }
        AttachmentPlaceholder.draw(box, in: context, frame: attachment.frame, environment: environment)
    }

    // MARK: Positions
    @MainActor
    func textOffset(closestTo point: CGPoint) -> Int {
        guard !lines.isEmpty else { return 0 }
        let index = lines.partitioningIndex { $0.frame.maxY > point.y }
        return lines[min(index, lines.count - 1)].textOffset(closestTo: point.x)
    }

    @MainActor
    func selectionRects(for range: NSRange) -> [CGRect] {
        // TextKit leaves out space that was added at the end of a line, which would show as a gap in the highlight.
        geometry.rects(for: clamped(range), type: .selection, joiningGapsUpTo: text.codeSpans.first?.kern ?? 0)
    }

    @MainActor
    func textRects(for range: NSRange) -> [CGRect] {
        geometry.rects(for: clamped(range), type: .standard)
    }

    @MainActor
    func caretRect(at offset: Int) -> CGRect {
        let index = lines.partitioningIndex { $0.range.location > offset }
        guard !lines.isEmpty else { return emptyLineRect }
        let line = lines[max(0, index - 1)]
        return CGRect(x: line.position(of: offset), y: line.frame.minY, width: 0, height: line.frame.height)
    }

    private func clamped(_ range: NSRange) -> NSRange {
        NSIntersectionRange(range, NSRange(location: 0, length: text.string.length))
    }

    // MARK: Links
    @MainActor
    func link(at point: CGPoint) -> UnitLink? {
        text.links.first { link in
            textRects(for: link.range).contains { $0.contains(point) }
        }
    }

    @MainActor
    func links() -> [UnitLink] {
        text.links
    }
}

/// Converts between character ranges and positions in a laid out text.
struct TextGeometry {
    struct Segment {
        var frame: CGRect
        /// The distance from the top of the frame to the baseline.
        let baseline: CGFloat
    }

    // MARK: - Public Properties
    let contentStorage: NSTextContentStorage
    let layoutManager: NSTextLayoutManager

    /// The width at which lines wrap, or `nil` if they do not.
    var width: CGFloat? {
        layoutManager.textContainer.map(\.size.width).flatMap { $0 > 0 ? $0 : nil }
    }

    // MARK: - Methods
    func textRange(_ range: NSRange) -> NSTextRange? {
        let start = contentStorage.documentRange.location
        guard let lower = contentStorage.location(start, offsetBy: range.location),
              let upper = contentStorage.location(lower, offsetBy: range.length)
        else { return nil }
        return NSTextRange(location: lower, end: upper)
    }

    /// The connected areas of a range, one or more for every line.
    func segments(
        for range: NSRange,
        type: NSTextLayoutManager.SegmentType = .standard,
        joiningGapsUpTo gap: CGFloat = 0,
    ) -> [Segment] {
        guard let textRange = textRange(range) else { return [] }
        var segments: [Segment] = []
        layoutManager.enumerateTextSegments(in: textRange, type: type, options: .rangeNotRequired) { _, frame, baseline, _ in
            // Text in several fonts or directions produces adjacent areas, and the last one can be reported twice.
            if let last = segments.last, last.frame.isAdjacent(to: frame, gap: gap + 0.5) {
                segments[segments.count - 1].frame = last.frame.union(frame)
            } else {
                segments.append(Segment(frame: frame, baseline: baseline))
            }
            return true
        }
        return segments
    }

    func rects(for range: NSRange, type: NSTextLayoutManager.SegmentType, joiningGapsUpTo gap: CGFloat = 0) -> [CGRect] {
        guard range.length > 0 else { return [] }
        return segments(for: range, type: type, joiningGapsUpTo: gap).map { segment in
            // The space at the end of a wrapped line can extend beyond the edge.
            guard let width, segment.frame.maxX > width, segment.frame.minX < width else { return segment.frame }
            var frame = segment.frame
            frame.size.width = width - frame.minX
            return frame
        }
    }

    func attachmentFrame(at offset: Int) -> CGRect {
        guard let location = textRange(NSRange(location: offset, length: 0))?.location,
              let fragment = layoutManager.textLayoutFragment(for: location)
        else { return .zero }
        return fragment.frameForTextAttachment(at: location)
            .offsetBy(dx: fragment.layoutFragmentFrame.minX, dy: fragment.layoutFragmentFrame.minY)
    }
}

extension CGRect {
    /// Whether both rectangles belong to the same line with at most a small gap between them.
    fileprivate func isAdjacent(to other: CGRect, gap: CGFloat) -> Bool {
        abs(minY - other.minY) < 0.5 && abs(maxY - other.maxY) < 0.5
            && other.minX <= maxX + gap && other.maxX >= minX - gap
    }
}
#endif
