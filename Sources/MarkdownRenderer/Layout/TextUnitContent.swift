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
/// The viewport mode of TextKit 2 estimates heights far too low for scrolling, so every segment is laid out completely.
///
/// `@unchecked Sendable`: The TextKit objects are created in the initializer, where no other thread knows them yet, and
/// are only used on the main actor afterwards. All properties without isolation are immutable values.
final class TextUnitContent: UnitContent, @unchecked Sendable {
    let size: CGSize
    let firstBaseline: CGFloat
    let drawingBounds: CGRect
    let reusableWidths: ClosedRange<CGFloat>
    let attachments: [UnitAttachment]

    /// The text with its attributes, for example to copy it.
    let text: ComposedText
    private let emptyLineRect: CGRect
    let codeBackgrounds: [CodeBackground]
    private let boxes: [AttachmentBox]
    private let lines: [TextLine]

    private let contentStorage = NSTextContentStorage()
    private let layoutManager = NSTextLayoutManager()

    /// The tint the links were last drawn with.
    @MainActor private var tint: PlatformColor?

    /// - Parameter width: The available width, or `nil` if lines never wrap.
    init(_ text: ComposedText, width: CGFloat?) {
        self.text = text
        let string = text.string

        // 0 means unlimited.
        let container = NSTextContainer(size: CGSize(width: width ?? 0, height: 0))
        container.lineFragmentPadding = 0
        layoutManager.textContainer = container
        contentStorage.addTextLayoutManager(layoutManager)
        contentStorage.textStorage?.setAttributedString(string)
        layoutManager.ensureLayout(for: contentStorage.documentRange)

        let usage = layoutManager.usageBoundsForTextContainer
        let isEmpty = string.length == 0
        self.lines = TextLine.lines(
            in: layoutManager,
            storage: contentStorage,
            equalHeight: text.hasEqualLineHeights ? text.emptyLineHeight : nil,
        )
        self.firstBaseline = lines.first?.baseline ?? text.emptyLineHeight * 0.8

        let height =
            if text.hasEqualLineHeights {
                // TextKit makes empty lines at the end too low.
                CGFloat(max(1, lines.count)) * text.emptyLineHeight
            } else {
                isEmpty ? text.emptyLineHeight : usage.height
            }
        // Whole numbers keep the units below on pixel boundaries at every display scale.
        self.size = CGSize(
            width: isEmpty ? 0 : usage.width.rounded(.up),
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
        self.drawingBounds = codeBackgrounds
            .reduce(CGRect(origin: .zero, size: CGSize(width: max(size.width, width ?? 0), height: size.height))) {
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
                isPlaceholder: box.placeholder != nil,
            ))
            boxes.append(box)
        }
        return (attachments, boxes)
    }

    @MainActor private var geometry: TextGeometry {
        TextGeometry(contentStorage: contentStorage, layoutManager: layoutManager)
    }

    // MARK: Drawing
    @MainActor
    func draw(in context: CGContext, dirtyRect: CGRect, environment: DrawingEnvironment) {
        if let color = text.codeBackground {
            context.setFillColor(color.cgColor)
            for background in codeBackgrounds where background.rect.intersects(dirtyRect) {
                context.addPath(background.path)
                context.fillPath()
            }
        }
        applyTint(environment.tint)

        // Glyphs can be larger than their line.
        let visible = dirtyRect.insetBy(dx: 0, dy: -text.emptyLineHeight)
        for line in lines[lines.partitioningIndex { $0.frame.maxY >= visible.minY }...] {
            guard line.frame.minY <= visible.maxY else { break }
            line.fragment.draw(at: line.frame.origin, in: context)
        }

        for (attachment, box) in zip(attachments, boxes) where attachment.frame.intersects(dirtyRect) {
            draw(attachment, box: box, in: context, environment: environment)
        }
    }

    /// Colors the links without changing the text, so units can be shared by views with different tints.
    @MainActor
    private func applyTint(_ color: PlatformColor) {
        guard !text.tintedRanges.isEmpty, tint != color else { return }
        tint = color
        for range in text.tintedRanges {
            guard let textRange = geometry.textRange(range) else { continue }
            layoutManager.setRenderingAttributes([.foregroundColor: color], for: textRange)
        }
    }

    @MainActor
    private func draw(
        _ attachment: UnitAttachment,
        box: AttachmentBox,
        in context: CGContext,
        environment: DrawingEnvironment,
    ) {
        let isTinted = text.tintedRanges.contains { NSLocationInRange(attachment.offset, $0) }
        let color = text.string.attribute(.foregroundColor, at: attachment.offset, effectiveRange: nil) as? PlatformColor
        let drawing = AttachmentDrawing(
            attachment: attachment,
            context: context,
            frame: attachment.frame,
            textColor: isTinted ? environment.tint : color ?? .black,
            displayScale: environment.displayScale,
        )
        context.saveGState()
        defer { context.restoreGState() }
        if !attachment.isPlaceholder, environment.drawAttachment?(drawing) == true { return }
        AttachmentPlaceholder.draw(box.placeholder, in: context, frame: attachment.frame, environment: environment)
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

    let contentStorage: NSTextContentStorage
    let layoutManager: NSTextLayoutManager

    /// The width at which lines wrap, or `nil` if they do not.
    var width: CGFloat? {
        layoutManager.textContainer.map(\.size.width).flatMap { $0 > 0 ? $0 : nil }
    }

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
