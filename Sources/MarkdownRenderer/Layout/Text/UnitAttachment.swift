#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// An image or a formula, which takes the place of a single character in the text.
///
/// Layout and pixels are separate, so that loading an image never blocks a layout and a loaded image can be released
/// again without one:
///
/// 1. A unit lists its attachments in ``UnitContent/attachments``. As long as nothing is known about an attachment, the
///    unit shows a placeholder: the alternative text of an image or the LaTeX source of a formula.
/// 2. Load or render the ``source`` and add its ``AttachmentMetrics`` to ``LayoutRequest/attachments``. The next layout
///    replaces the affected units and reuses all others.
/// 3. Draw the pixels in ``DrawingEnvironment/drawAttachment``. Returning `false` shows an empty box, for example while a
///    released image is loaded again. Afterwards a redraw is enough.
struct UnitAttachment: Sendable, Hashable {
    enum Source: Sendable, Hashable {
        case image(String)
        /// The font size belongs to the identity, because a formula in a heading is a different image.
        case math(String, MarkdownMathConfiguration.Style, fontSize: CGFloat)

        // MARK: - Public Properties
        /// The length of the address or the formula. An address can contain a whole image.
        var byteCount: Int {
            switch self {
            case let .image(address): address.utf8.count
            case let .math(latex, _, _): latex.utf8.count
            }
        }

        /// Whether the address contains the image itself, or the formula is unusually long.
        var isLong: Bool { byteCount > Self.shortLength }

        // MARK: - Private Properties
        private static let shortLength = 1000

        // MARK: - Methods
        /// Only looks at the length and the end of a long address. Views look up their images all the time while somebody
        /// scrolls,
        /// and reading several megabytes for that would take too long.
        func hash(into hasher: inout Hasher) {
            switch self {
            case let .image(address) where isLong:
                hasher.combine(byteCount)
                hasher.combine(address.utf8.suffix(100).reduce(into: 0) { $0 = $0 &* 31 &+ Int($1) })
            case let .image(address): hasher.combine(address)
            case let .math(latex, style, fontSize):
                hasher.combine(latex)
                hasher.combine(style)
                hasher.combine(fontSize)
            }
        }
    }

    let source: Source
    /// The alternative text of an image or the LaTeX source of a formula.
    let label: String
    /// The position of the character relative to the beginning of the segment.
    let offset: Int
    /// The frame in the coordinate system of the content, for example to place a view above it.
    let frame: CGRect
    /// Whether the size of the attachment was not known when the unit was laid out.
    let isPlaceholder: Bool
    var cornerRadius: CGFloat = 0
}

/// The space an attachment needs. Images that are wider than the text are scaled down.
struct AttachmentMetrics: Sendable, Hashable {
    var size: CGSize
    /// The distance from the baseline to the bottom edge.
    var descent: CGFloat = 0
    /// Whether the image is still loading. The layout then reserves the space from the theme.
    var isLoading = false

    static let loading = AttachmentMetrics(size: .zero, isLoading: true)
}

typealias AttachmentSizes = [UnitAttachment.Source: AttachmentMetrics]

/// The parameters for drawing an attachment.
struct AttachmentDrawing {
    let attachment: UnitAttachment
    /// The part of the document around the attachment, which tells two copies of the same image apart.
    let segment: MarkdownSegment.ID?
    let context: CGContext
    /// The area to fill. The coordinate system is flipped, as for ``UnitContent/draw(in:dirtyRect:environment:)``.
    let frame: CGRect
    /// The color of the surrounding text, used to tint formulas.
    let textColor: PlatformColor
    let displayScale: CGFloat
}

extension MarkdownSegment.Content {
    /// The attachments in reading order.
    func attachmentSources(style: ResolvedStyle) -> [UnitAttachment.Source] {
        var sources: [UnitAttachment.Source] = []
        switch self {
        case let .paragraph(inlines):
            inlines.collectAttachments(into: &sources, fontSize: style.bodyMetrics.pointSize)
        case let .heading(level, inlines):
            inlines.collectAttachments(into: &sources, fontSize: style.headingMetrics(level: level).pointSize)
        case let .table(chunk):
            for (row, cells) in chunk.rows.enumerated() {
                for (column, cell) in cells.enumerated() where cell.containsAttachment {
                    let fontSize = chunk.fontSize(row: row, column: column, style: style)
                    cell.collectAttachments(into: &sources, fontSize: fontSize)
                }
            }
        case let .math(latex):
            sources.append(.math(latex, .display, fontSize: style.bodyMetrics.pointSize))
        case .code, .html, .thematicBreak:
            break
        }
        return sources
    }
}

extension [MarkdownInline] {
    // MARK: - Private Properties
    fileprivate var containsAttachment: Bool {
        contains { inline in
            switch inline {
            case .image, .math, .displayMath: true
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children): children.containsAttachment
            case let .link(link): link.content.containsAttachment
            case .text, .code, .keyboardInput, .html, .footnoteReference, .softBreak, .lineBreak: false
            }
        }
    }

    // MARK: - Methods
    fileprivate func collectAttachments(into sources: inout [UnitAttachment.Source], fontSize: CGFloat) {
        for inline in self {
            switch inline {
            case let .image(image): sources.append(.image(image.source))
            case let .math(latex), let .displayMath(latex): sources.append(.math(latex, .inline, fontSize: fontSize))
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children):
                children.collectAttachments(into: &sources, fontSize: fontSize)
            case let .link(link): link.content.collectAttachments(into: &sources, fontSize: fontSize)
            case .text, .code, .keyboardInput, .html, .footnoteReference, .softBreak, .lineBreak: break
            }
        }
    }
}

/// Reserves the space of an attachment in the text. The pixels are drawn by ``TextUnitContent``.
final class AttachmentBox: NSTextAttachment {
    // MARK: - Public Properties
    let source: UnitAttachment.Source
    let label: String
    let metrics: AttachmentMetrics
    let cornerRadius: CGFloat
    /// The text that is shown instead of the attachment.
    ///
    /// The document text contains one character for an attachment. A layout of its own can show a text of any length in
    /// its place, without changing the text that is selected or copied.
    let placeholder: TextUnitContent?

    // MARK: - Initializers
    init(
        source: UnitAttachment.Source,
        label: String,
        metrics: AttachmentMetrics,
        cornerRadius: CGFloat = AttachmentPlaceholder.cornerRadius,
        placeholder: TextUnitContent? = nil,
    ) {
        self.source = source
        self.label = label
        self.metrics = metrics
        self.cornerRadius = cornerRadius
        self.placeholder = placeholder
        super.init(data: nil, ofType: nil)
        // Views can only be created on the main thread.
        allowsTextAttachmentView = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    // MARK: - Methods
    override func attachmentBounds(
        for _: [NSAttributedString.Key: Any],
        location _: any NSTextLocation,
        textContainer _: NSTextContainer?,
        proposedLineFragment _: CGRect,
        position _: CGPoint,
    ) -> CGRect {
        CGRect(x: 0, y: -metrics.descent, width: metrics.size.width, height: metrics.size.height)
    }

    override func image(
        for _: CGRect,
        attributes _: [NSAttributedString.Key: Any] = [:],
        location _: any NSTextLocation,
        textContainer _: NSTextContainer?,
    ) -> PlatformImage? {
        // Without this, TextKit draws the icon of a missing file.
        nil
    }
}
#endif
