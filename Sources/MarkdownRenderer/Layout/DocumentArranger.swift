#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore
import SwiftUI

/// Decides how much space every unit gets and stacks the units from top to bottom.
///
/// Everything that does not depend on the heights is computed once. ``arrange()`` is cheap and can be called again
/// whenever more units have a content.
struct DocumentArranger {
    struct Slot {
        let segment: MarkdownSegment
        let key: UnitKey
        /// The distance from the leading edge of the document to the content.
        let leading: CGFloat
        /// The indentation added by each of the surrounding containers.
        let indentations: [CGFloat]
        let spacingBefore: CGFloat
        /// The distance between the content and the background around it.
        let padding: Padding
        var content: (any UnitContent)?
        var estimate: HeightEstimator.Estimate?

        var height: CGFloat { content?.size.height ?? estimate?.size.height ?? 0 }
        var firstBaseline: CGFloat { content?.firstBaseline ?? estimate?.firstBaseline ?? 0 }
        var isRightToLeft: Bool { key.identity.isRightToLeft }
    }

    struct Padding {
        var horizontal: CGFloat = 0
        var top: CGFloat = 0
        var bottom: CGFloat = 0
    }

    /// The part of the width that containers can use, so there is room for text even in deeply nested lists.
    private static let maximumIndentation: CGFloat = 0.6

    let width: CGFloat
    let style: ResolvedStyle
    private(set) var slots: [Slot] = []

    private var theme: MarkdownTheme { style.style.theme }

    init(document: MarkdownDocument, width: CGFloat, style: ResolvedStyle, attachmentSizes: AttachmentSizes) {
        self.width = width
        self.style = style
        slots.reserveCapacity(document.segments.count)

        let directions = Self.directions(of: document.segments, default: style.style.layoutDirection == .rightToLeft)
        let markers = MarkerMetrics(style: style, segments: document.segments)
        // SwiftUI sometimes asks for the size at a width of zero, and a line for every letter would be very slow.
        let minimumWidth = 2 * style.bodyMetrics.pointSize
        for (index, segment) in document.segments.enumerated() {
            let previous = slots.last
            var remainingIndentation = width * Self.maximumIndentation
            let indentations = segment.containers.enumerated().map { depth, container in
                // Only the first unit of a list item has the marker, and the others are indented like that one.
                if let previous, depth < previous.segment.containers.count,
                   previous.segment.containers[depth].id == container.id
                {
                    return previous.indentations[depth]
                }
                return indentation(of: container, markers: markers)
            }.map { indentation in
                let allowed = min(indentation, remainingIndentation)
                remainingIndentation -= allowed
                return allowed
            }
            let leading = indentations.reduce(0, +)
            let padding = padding(of: segment)
            let isTable = if case .table = segment.content { true } else { false }
            slots.append(Slot(
                segment: segment,
                key: UnitKey(
                    identity: UnitKey.Identity(
                        content: segment.content.normalized,
                        isQuoted: segment.containers.contains(where: \.isBlockQuote),
                        isRightToLeft: directions[index],
                        attachments: Self.knownSizes(of: segment.content, style: style, in: attachmentSizes),
                        style: isTable ? style.id.table : style.id.text,
                    ),
                    width: max(minimumWidth, width - leading - 2 * padding.horizontal),
                ),
                leading: leading + padding.horizontal,
                indentations: indentations,
                spacingBefore: previous.map { spacing(between: $0.segment, and: segment) } ?? 0,
                padding: padding,
            ))
        }
    }

    mutating func setContent(_ content: any UnitContent, at index: Int) {
        slots[index].content = content
    }

    mutating func setEstimate(_ estimate: HeightEstimator.Estimate, at index: Int) {
        slots[index].estimate = estimate
    }

    // MARK: Spacing
    private func indentation(of container: MarkdownSegment.Container, markers: MarkerMetrics) -> CGFloat {
        switch container {
        case .blockQuote: theme.blockQuote.indentation
        case let .listItem(id, marker, _): max(theme.list.indentation, markers.indentation(for: marker, item: id))
        case let .footnote(id, marker): max(theme.list.indentation, markers.indentation(for: marker, item: id))
        }
    }

    private func padding(of segment: MarkdownSegment) -> Padding {
        guard case let .code(chunk) = segment.content else { return Padding() }
        let padding = theme.codeBlock.padding
        return Padding(horizontal: padding, top: chunk.isFirst ? padding : 0, bottom: chunk.isLast ? padding : 0)
    }

    private func spacing(between previous: MarkdownSegment, and segment: MarkdownSegment) -> CGFloat {
        // The chunks of a code block have to look like one block.
        if previous.id.block == segment.id.block, case .code = segment.content { return 0 }
        let isTight = isInTightList(previous, segment) && !previous.content.isBox && !segment.content.isBox
        // Items must not be closer to each other than the lines of one item.
        var spacing = isTight ? theme.list.itemSpacing + style.style.lineSpacing : theme.blockSpacing
        if case .heading = segment.content {
            spacing += theme.headings.spacingBefore
        }
        return spacing
    }

    /// Whether the innermost list that contains both segments has no blank lines between its items.
    private func isInTightList(_ first: MarkdownSegment, _ second: MarkdownSegment) -> Bool {
        var innermost: MarkdownSegment.Container?
        for (lhs, rhs) in zip(first.containers, second.containers) {
            guard lhs.id == rhs.id else {
                // Two items of the same list, or unrelated containers.
                if case .listItem = lhs, case .listItem = rhs, lhs.id.path.dropLast() == rhs.id.path.dropLast() {
                    innermost = rhs
                }
                break
            }
            innermost = rhs
        }
        if case let .listItem(_, _, isLoose) = innermost { return !isLoose }
        return false
    }

    // MARK: Writing direction
    /// Returns for every segment whether it is laid out from right to left.
    ///
    /// The text decides, not only the language of the app: an Arabic answer in an English app is mirrored, including its
    /// list markers and quote bars. All parts of a top-level block share one direction, so a list never looks mixed.
    private static func directions(of segments: [MarkdownSegment], default isRightToLeft: Bool) -> [Bool] {
        var directions: [Bool] = []
        directions.reserveCapacity(segments.count)
        var start = 0
        while start < segments.count {
            let block = segments[start].id.block.path.first
            var end = start
            var statistics = TextStatistics()
            while end < segments.count, segments[end].id.block.path.first == block {
                // The beginning of a long list is enough to recognize the language.
                if end - start < 8 {
                    segments[end].content.addProse(to: &statistics)
                }
                end += 1
            }
            directions.append(contentsOf: repeatElement(statistics.isRightToLeft(default: isRightToLeft), count: end - start))
            start = end
        }
        return directions
    }

    private static func knownSizes(
        of content: MarkdownSegment.Content,
        style: ResolvedStyle,
        in sizes: AttachmentSizes,
    ) -> [AttachmentMetrics?] {
        guard !sizes.isEmpty else { return [] }
        let known = content.attachmentSources(style: style).map { sizes[$0] }
        return known.contains { $0 != nil } ? known : []
    }

    // MARK: Arranging
    func arrange() -> DocumentLayout {
        var units: [LayoutUnit] = []
        units.reserveCapacity(slots.count)
        var decorations: [LayoutDecoration] = []
        var quotes: [(id: MarkdownBlock.ID, decoration: Int)] = []
        var codeStart: (y: CGFloat, textOffset: Int) = (0, 0)
        var usedWidth: CGFloat = 0
        var y: CGFloat = 0

        for slot in slots {
            y += slot.spacingBefore
            let top = y
            let frame = CGRect(
                x: slot.isRightToLeft ? width - slot.leading - slot.key.width : slot.leading,
                y: top + slot.padding.top,
                width: slot.key.width,
                height: slot.height,
            )
            y = frame.maxY + slot.padding.bottom
            units.append(LayoutUnit(
                segment: slot.segment,
                key: slot.key,
                frame: frame,
                state: slot.content.map { .ready($0) } ?? .estimated,
            ))
            let contentWidth = slot.content?.size.width ?? slot.estimate?.size.width ?? 0
            usedWidth = max(usedWidth, slot.leading + slot.padding.horizontal + min(contentWidth, slot.key.width))

            let textOffset = slot.segment.textRange.location
            func add(
                _ kind: LayoutDecoration.Kind,
                leading: CGFloat,
                y: CGFloat,
                width: CGFloat,
                height: CGFloat,
                textOffset: Int = textOffset,
            ) {
                let x = slot.isRightToLeft ? self.width - leading - width : leading
                decorations.append(LayoutDecoration(
                    kind: kind,
                    frame: CGRect(x: x, y: y, width: width, height: height),
                    textOffset: textOffset,
                    isRightToLeft: slot.isRightToLeft,
                ))
            }

            var quoteCount = 0
            var leading: CGFloat = 0
            for (container, indentation) in zip(slot.segment.containers, slot.indentations) {
                switch container {
                case let .blockQuote(id):
                    if quoteCount < quotes.count, quotes[quoteCount].id == id {
                        decorations[quotes[quoteCount].decoration].extend(to: y)
                    } else {
                        quotes.removeSubrange(quoteCount...)
                        quotes.append((id, decorations.count))
                        add(.quoteBar, leading: leading, y: top, width: theme.blockQuote.barWidth, height: y - top)
                    }
                    quoteCount += 1
                case let .listItem(_, marker?, _), let .footnote(_, marker?):
                    let size = MarkerMetrics.size(of: marker, style: style)
                    let baseline = frame.minY + slot.firstBaseline
                    add(
                        .marker(marker),
                        leading: leading + indentation - MarkerMetrics.gap(style: style) - size.width,
                        y: baseline - MarkerMetrics.ascent(of: marker, style: style),
                        width: size.width,
                        height: size.height,
                    )
                case .listItem, .footnote:
                    break
                }
                leading += indentation
            }
            quotes.removeSubrange(quoteCount...)

            switch slot.segment.content {
            case let .code(chunk):
                codeStart = chunk.isFirst ? (top, textOffset) : codeStart
                guard chunk.isLast else { break }
                add(
                    .codeBackground,
                    leading: leading,
                    y: codeStart.y,
                    width: width - leading,
                    height: y - codeStart.y,
                    textOffset: codeStart.textOffset,
                )
            case .thematicBreak:
                add(.thematicBreak, leading: leading, y: frame.minY, width: slot.key.width, height: frame.height)
            default:
                break
            }
        }

        return DocumentLayout(
            width: width,
            size: CGSize(width: min(usedWidth, width), height: y),
            units: units,
            decorations: decorations.sorted { $0.frame.minY < $1.frame.minY },
            style: style,
        )
    }
}

extension LayoutDecoration {
    fileprivate mutating func extend(to maxY: CGFloat) {
        var frame = frame
        frame.size.height = maxY - frame.minY
        self = LayoutDecoration(kind: kind, frame: frame, textOffset: textOffset, isRightToLeft: isRightToLeft)
    }
}

extension MarkdownSegment.Container {
    var id: MarkdownBlock.ID {
        switch self {
        case let .blockQuote(id), let .listItem(id, _, _), let .footnote(id, _): id
        }
    }

    fileprivate var isBlockQuote: Bool {
        if case .blockQuote = self { true } else { false }
    }
}

extension MarkdownSegment.Content {
    /// The content without properties that do not influence its layout, so a growing code block keeps its finished chunks.
    fileprivate var normalized: Self {
        guard case let .code(chunk) = self else { return self }
        return .code(MarkdownSegment.CodeChunk(language: nil, code: chunk.code, isFirst: false, isLast: false))
    }

    /// Whether the content has edges of its own and therefore needs more space around it than text.
    fileprivate var isBox: Bool {
        switch self {
        case .code, .table, .math, .thematicBreak: true
        case .paragraph, .heading, .html: false
        }
    }
}
#endif
