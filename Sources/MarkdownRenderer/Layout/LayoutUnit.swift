#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore
import SwiftUI

/// The laid out content of a segment.
///
/// Implementations wrap TextKit objects, which may only be used by one thread at a time. They follow one rule that makes
/// them safe to share: the initializer does all the work on whatever thread it is called, and afterwards the TextKit
/// objects are only touched on the main actor. Properties without isolation must be immutable.
protocol UnitContent: AnyObject, Sendable {
    /// The size of the content, which can be wider than the space available for it.
    ///
    /// The width is the one the content needs. Text that is not aligned to the left still starts further to the right.
    var size: CGSize { get }

    /// The distance from the top to the first baseline, which aligns the marker of a list item.
    var firstBaseline: CGFloat { get }

    /// The area ``draw(in:dirtyRect:environment:)`` touches. It can exceed ``size``, for example with slanted glyphs.
    ///
    /// A layer that shows the content has to be at least this large, otherwise it cuts off the edges.
    var drawingBounds: CGRect { get }

    /// The available widths for which another layout would give the same result, so this one can be used again.
    var reusableWidths: ClosedRange<CGFloat> { get }

    /// The images and formulas in the content in reading order.
    var attachments: [UnitAttachment] { get }

    /// Draws the content into a context with a flipped coordinate system whose origin is the top left corner.
    ///
    /// Dynamic colors resolve with the current trait collection or appearance.
    @MainActor
    func draw(in context: CGContext, dirtyRect: CGRect, environment: DrawingEnvironment)

    /// The areas behind the text from back to front, in the same coordinate system.
    ///
    /// They are separate, because the highlight of a selection belongs in between. An opaque background would hide it.
    @MainActor
    func background(reveals: [Reveal], displayScale: CGFloat) -> [BackgroundShape]

    // Offsets and ranges count UTF-16 code units and start at 0 for the beginning of the segment.

    @MainActor
    func textOffset(closestTo point: CGPoint) -> Int

    /// The areas to highlight for a selection, from top to bottom.
    ///
    /// Lines whose end is selected are highlighted up to the edge, like in a system text view. Lines with text in both
    /// directions can have several areas.
    @MainActor
    func selectionRects(for range: NSRange) -> [CGRect]

    /// The areas covered by the text itself, for example to highlight a link or to describe it to VoiceOver.
    @MainActor
    func textRects(for range: NSRange) -> [CGRect]

    /// The position of the insertion point before a character. The width is always 0.
    @MainActor
    func caretRect(at offset: Int) -> CGRect

    /// The link at a point, or `nil` if there is none.
    @MainActor
    func link(at point: CGPoint) -> UnitLink?

    /// All links in reading order, needed for accessibility and focus.
    @MainActor
    func links() -> [UnitLink]
}

struct UnitLink: Sendable, Hashable {
    let destination: String
    /// The range relative to the beginning of the segment.
    let range: NSRange
}

/// Values that are only known when drawing and never influence the layout.
struct DrawingEnvironment {
    /// The color of links that have no color in the theme.
    var tint: PlatformColor
    var displayScale: CGFloat
    /// Replaces the color of text without a color of its own, as chosen by the style of a table.
    var textColor: PlatformColor?

    /// The parts of the text that are still appearing. They must not overlap.
    ///
    /// The ranges refer to the same text as those of the receiver: the whole document for ``DocumentLayout``, and a
    /// single segment for ``UnitContent``. See ``relative(to:codeColors:highlightColors:)``.
    var reveals: [Reveal] = []

    /// The colors of code, or `nil` for the color of normal text. Only used for a single segment.
    var codeColors: CodeColors?

    /// The colors of highlighted text, which replace all others. Only used for a single segment.
    var highlightColors: [TextColorSpan] = []

    /// Draws an image or a formula. Without it, or if it returns `false`, the placeholder is drawn.
    var drawAttachment: (@MainActor (AttachmentDrawing) -> Bool)?

    /// The environment for drawing the content of a single segment.
    func relative(
        to segment: MarkdownSegment,
        codeColors: CodeColors?,
        highlightColors: [TextColorSpan] = [],
    ) -> DrawingEnvironment {
        var environment = self
        environment.reveals = reveals.relative(to: segment)
        environment.codeColors = codeColors
        environment.highlightColors = highlightColors
        return environment
    }
}

/// A segment together with its position in the document.
struct LayoutUnit: Sendable, Identifiable {
    enum State: Sendable {
        case ready(any UnitContent)
        /// The content is still being laid out, so the frame is an estimate.
        case estimated
    }

    /// The distance between a unit and the edges of the background around it.
    struct Padding: Sendable, Hashable {
        var horizontal: CGFloat = 0
        var top: CGFloat = 0
        var bottom: CGFloat = 0
    }

    let segment: MarkdownSegment
    /// Everything the content was laid out for. Units with equal keys have interchangeable contents.
    let key: UnitKey
    /// The visible area of the content in the coordinate system of the document.
    ///
    /// Wider content scrolls or overflows, depending on ``MarkdownTableLayout``.
    var frame: CGRect
    var padding = Padding()
    var state: State
    /// How far wide content is scrolled to the left inside of ``frame``.
    var contentOffset: CGFloat = 0
    /// Whether content that is wider than ``frame`` is drawn beyond it, instead of being cut off.
    var isOverflowing = false
    /// The colors of code, or `nil` for the color of normal text.
    var codeColors: CodeColors?

    var id: MarkdownSegment.ID { segment.id }

    var content: (any UnitContent)? {
        if case let .ready(content) = state { content } else { nil }
    }
}

/// Something that is drawn behind or next to the units, such as the bar of a block quote.
struct LayoutDecoration: Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        case quoteBar
        case codeBackground(Color, cornerRadius: CGFloat)
        /// The background of the line above the code, which is only rounded at the top.
        case codeHeader(Color, cornerRadius: CGFloat)
        case codeSeparator(Color)
        case codeBorder(MarkdownStroke, cornerRadius: CGFloat)
        case codeLanguage(String, Color)
        /// The place for a button that copies a code block. The views show a real one there.
        case copyButton(MarkdownBlock.ID, Color)
        case marker(MarkdownSegment.Marker)
        case thematicBreak
    }

    let kind: Kind
    let frame: CGRect
    /// The beginning of the first segment it belongs to in ``MarkdownDocument/text``.
    let textOffset: Int
    /// Whether the text next to a marker runs from right to left.
    var isRightToLeft = false
}

/// The position of all units of a document for a certain width.
struct DocumentLayout: Sendable {
    /// The width that was available.
    let width: CGFloat
    /// The size the document needs. A short message is narrower than ``width``, so a chat bubble can shrink to fit.
    ///
    /// The frames still refer to ``width``. After shrinking, the view has to ask for a layout with its new width, which
    /// reuses the contents of left-aligned text.
    let size: CGSize
    /// The units from top to bottom.
    private(set) var units: [LayoutUnit]
    /// The decorations sorted by the top edge of their frame.
    let decorations: [LayoutDecoration]
    /// The fonts and colors for ``decorations``, or `nil` for an empty layout.
    let style: ResolvedStyle?
    /// Where the next call to ``LayoutEngine/layout(_:reusing:budget:)`` goes on, or `nil` if the layout is complete.
    var continuation: LayoutContinuation?

    static let empty = DocumentLayout(width: 0, size: .zero, units: [], decorations: [], style: nil)

    var isComplete: Bool {
        units.allSatisfy { $0.content != nil }
    }

    /// Changes the colors of code, which does not move anything.
    mutating func setCodeColors(_ colors: CodeColors?, at index: Int) {
        units[index].codeColors = colors
    }

    /// Scrolls wide content. All chunks of a code block move together, although they differ in width.
    mutating func setOffset(_ offset: CGFloat, of content: WideContent) {
        for index in content.units {
            units[index].contentOffset = offset
        }
    }

    /// The indices of the units that intersect a vertical range.
    func unitIndices(in rect: CGRect) -> Range<Int> {
        let lower = units.partitioningIndex { $0.frame.maxY >= rect.minY }
        let upper = units.partitioningIndex { $0.frame.minY > rect.maxY }
        return lower ..< max(lower, upper)
    }

    /// The index of the unit that contains an offset in ``MarkdownDocument/text``.
    func unitIndex(forTextOffset offset: Int) -> Int? {
        let index = units.partitioningIndex { $0.segment.textRange.location > offset }
        return index > 0 ? index - 1 : units.isEmpty ? nil : 0
    }

    /// The index of the unit that is closest to a vertical position.
    func unitIndex(closestTo y: CGFloat) -> Int? {
        guard !units.isEmpty else { return nil }
        let index = units.partitioningIndex { $0.frame.maxY >= y }
        guard index < units.count else { return units.count - 1 }
        guard index > 0, y < units[index].frame.minY else { return index }
        let previous = y - units[index - 1].frame.maxY
        let next = units[index].frame.minY - y
        return previous <= next ? index - 1 : index
    }
}

extension RandomAccessCollection {
    /// Returns the first index for which a predicate holds, assuming it holds for all indices after that one.
    func partitioningIndex(where predicate: (Element) -> Bool) -> Index {
        var lower = startIndex
        var remaining = count
        while remaining > 0 {
            let half = remaining / 2
            let middle = index(lower, offsetBy: half)
            if predicate(self[middle]) {
                remaining = half
            } else {
                lower = index(after: middle)
                remaining -= half + 1
            }
        }
        return lower
    }
}
#endif
