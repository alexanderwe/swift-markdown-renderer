#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

/// Decides how much space every unit gets and stacks the units from top to bottom.
///
/// Everything that does not depend on the heights is computed once. ``arrange()`` is cheap and can be called again
/// whenever more units have a content.
struct DocumentArranger {
    struct Slot {
        let segment: MarkdownSegment
        /// Contains no format for a table that was not measured yet.
        fileprivate(set) var key: UnitKey
        /// The distance from the leading edge of the document to the content.
        let leading: CGFloat
        /// The indentation added by each of the surrounding containers.
        let indentations: [CGFloat]
        let spacingBefore: CGFloat
        /// The distance between the content and the background around it.
        let padding: LayoutUnit.Padding
        /// The style of a code block, or `nil` for everything else.
        let codeBlock: CodeBlockMetrics?
        var content: (any UnitContent)?
        var estimate: HeightEstimator.Estimate?

        var height: CGFloat { content?.size.height ?? estimate?.size.height ?? 0 }
        var firstBaseline: CGFloat { content?.firstBaseline ?? estimate?.firstBaseline ?? 0 }
        var isRightToLeft: Bool { key.identity.isRightToLeft }

        /// Whether ``DocumentArranger/measureTable(at:)`` is necessary before this unit can be laid out.
        var needsMeasuredTable: Bool {
            guard key.identity.table == nil, key.identity.customBlock == nil, case .table = segment.content else { return false }
            return true
        }
    }

    // MARK: - Public Properties
    let width: CGFloat
    let style: ResolvedStyle
    private(set) var slots: [Slot] = []

    // MARK: - Private Properties
    /// The part of the width that containers can use, so there is room for text even in deeply nested lists.
    private static let maximumIndentation: CGFloat = 0.6

    private let factory: UnitContentFactory

    private var theme: MarkdownTheme { style.style.theme }

    // MARK: - Initializers
    /// - Parameter measuresTables: Whether to find out the width of the columns of all tables. Otherwise only those are known
    ///   that were measured before. This takes much longer than everything else, because it looks at every cell.
    init(
        document: MarkdownDocument,
        width: CGFloat,
        style: ResolvedStyle,
        attachmentSizes: AttachmentSizes,
        customBlocks: CustomBlockSizes = CustomBlockSizes(),
        cache: LayoutCache = .shared,
        measuresTables: Bool = true,
    ) {
        self.width = width
        self.style = style
        self.factory = UnitContentFactory(style: style, attachmentSizes: attachmentSizes, cache: cache)
        slots.reserveCapacity(document.segments.count)

        let directions = document.segments.areRightToLeft(default: style.style.layoutDirection == .rightToLeft)
        let markers = MarkerMetrics(style: style, segments: document.segments)
        // SwiftUI sometimes asks for the size at a width of zero, and a line for every letter would be very slow.
        let minimumWidth = 2 * style.bodyMetrics.pointSize
        // All chunks of a table have columns of the same width, so their formats are found together.
        var tableFormats: [TableFormat]?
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
            let customBlock = customBlocks.entry(for: segment)
            let codeBlock: CodeBlockMetrics?
            let padding: LayoutUnit.Padding
            if customBlock == nil, case let .code(chunk) = segment.content {
                let metrics = style.codeBlock(language: chunk.language)
                (codeBlock, padding) = (metrics, metrics.padding(of: chunk))
            } else {
                (codeBlock, padding) = (nil, LayoutUnit.Padding())
            }
            let unitWidth = max(minimumWidth, width - leading - padding.leading - padding.trailing)
            let isQuoted = segment.containers.contains(where: \.isBlockQuote)
            var tableFormat: TableFormat?
            if customBlock == nil, case let .table(chunk) = segment.content {
                if chunk.isFirst {
                    tableFormats = factory.tableFormats(
                        for: document.segments[index...].prefix { $0.id.block == segment.id.block },
                        width: unitWidth,
                        isQuoted: isQuoted,
                        measures: measuresTables,
                    )
                }
                tableFormat = tableFormats?[segment.id.part]
            }
            let metrics = customBlock?.metrics(width: unitWidth)
            slots.append(Slot(
                segment: segment,
                key: UnitKey(
                    identity: UnitKey.Identity(
                        content: segment.content.normalized,
                        isQuoted: isQuoted,
                        isRightToLeft: directions[index],
                        attachments: segment.mayContainAttachments
                            ? segment.content.knownSizes(style: style, in: attachmentSizes)
                            : [],
                        style: style.id.text,
                        table: tableFormat,
                        customBlock: metrics,
                    ),
                    width: unitWidth,
                ),
                leading: leading + padding.leading,
                indentations: indentations,
                spacingBefore: previous.map {
                    theme.spacing(between: $0.segment, and: segment, lineSpacing: style.style.lineSpacing)
                } ?? 0,
                padding: padding,
                codeBlock: codeBlock,
                content: metrics.map { metrics in
                    CustomBlockContent(
                        metrics,
                        width: unitWidth,
                        isRightToLeft: directions[index],
                        firstBaseline: style.bodyMetrics.ascent,
                    )
                },
            ))
        }
    }

    // MARK: - Methods
    /// Finds out the width of the columns of a table.
    ///
    /// - Parameter index: The index of any unit of the table.
    /// - Returns: The indices of all units of the table.
    mutating func measureTable(at index: Int) -> Range<Int> {
        let slot = slots[index]
        let start = index - slot.segment.id.part
        let units = start ..< start + slots[start...].prefix { $0.segment.id.block == slot.segment.id.block }.count
        let formats = factory.tableFormats(
            for: slots[units].map(\.segment)[...],
            width: slot.key.width,
            isQuoted: slot.key.identity.isQuoted,
            measures: true,
        ) ?? []
        for (index, format) in zip(units, formats) {
            var identity = slots[index].key.identity
            identity.table = format
            slots[index].key = UnitKey(identity: identity, width: slots[index].key.width)
        }
        return units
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

    // MARK: Arranging
    func arrange() -> DocumentLayout {
        var units: [LayoutUnit] = []
        units.reserveCapacity(slots.count)
        var decorations: [LayoutDecoration] = []
        var quotes: [(id: MarkdownBlock.ID, decoration: Int)] = []
        var codeStart: (y: CGFloat, textOffset: Int, isEmpty: Bool) = (0, 0, true)
        var usedWidth: CGFloat = 0
        var y: CGFloat = 0

        for slot in slots {
            y += slot.spacingBefore
            let top = y
            let isCodeStart = if case let .code(chunk) = slot.segment.content { chunk.isFirst } else { false }
            let header = isCodeStart ? slot.codeBlock?.header : nil
            let frame = CGRect(
                x: slot.isRightToLeft ? width - slot.leading - slot.key.width : slot.leading,
                y: top + (header?.height ?? 0) + slot.padding.top,
                width: slot.key.width,
                height: slot.height,
            )
            y = frame.maxY + slot.padding.bottom
            var unit = LayoutUnit(
                segment: slot.segment,
                key: slot.key,
                frame: frame,
                padding: slot.padding,
                state: slot.content.map { .ready($0) } ?? .estimated,
                isOverflowing: slot.key.identity.table != nil && style.style.tableLayout == .overflows,
            )
            // The beginning is always visible first.
            unit.contentOffset = unit.startsAtRightEdge ? unit.excessWidth : 0
            unit.codeColors = slot.codeBlock?.colors
            units.append(unit)
            let contentWidth = slot.content?.size.width ?? slot.estimate?.size.width ?? 0
            usedWidth = max(usedWidth, slot.leading + slot.padding.trailing + min(contentWidth, slot.key.width))
            usedWidth = max(usedWidth, slot.leading - slot.padding.leading + (header?.width ?? 0))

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
                // Blocks with a view of the app have no style.
                guard let style = slot.codeBlock else { break }
                if chunk.isFirst { codeStart = (top, textOffset, chunk.code.isEmpty) }
                guard chunk.isLast else { break }
                for part in style.decorations(
                    size: CGSize(width: width - leading, height: y - codeStart.y),
                    copying: codeStart.isEmpty ? nil : slot.segment.id.block,
                ) {
                    add(
                        part.kind,
                        leading: leading + part.frame.minX,
                        y: codeStart.y + part.frame.minY,
                        width: part.frame.width,
                        height: part.frame.height,
                        textOffset: codeStart.textOffset,
                    )
                }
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
            decorations: decorations.sorted { first, second in
                (first.frame.minY, first.kind.level) < (second.frame.minY, second.kind.level)
            },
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

extension MarkdownSegment.Content {
    // MARK: - Private Properties
    /// The content without properties that do not influence its layout, so a growing code block keeps its finished chunks.
    fileprivate var normalized: Self {
        switch self {
        case let .code(chunk):
            .code(MarkdownSegment.CodeChunk(language: nil, code: chunk.code, isFirst: false, isLast: false))
        case let .table(chunk):
            // The format contains what matters.
            .table(MarkdownSegment.TableChunk(alignments: [], rows: chunk.rows, firstRow: 0, isLast: false))
        default:
            self
        }
    }

    // MARK: - Methods
    /// The sizes of the attachments in reading order, or an empty array if none is known.
    func knownSizes(style: ResolvedStyle, in sizes: AttachmentSizes) -> [AttachmentMetrics?] {
        guard !sizes.isEmpty else { return [] }
        let known = attachmentSources(style: style).map { sizes[$0] }
        return known.contains { $0 != nil } ? known : []
    }
}
#endif
