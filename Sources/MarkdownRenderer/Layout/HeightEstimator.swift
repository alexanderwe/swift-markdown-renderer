#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

/// Predicts the size of units that are not laid out yet, so scroll bars and positions are close to the final ones.
struct HeightEstimator {
    struct Estimate {
        var size: CGSize
        var firstBaseline: CGFloat
    }

    /// Adds up the width of characters and counts the lines they fill.
    private struct LineCounter {
        // MARK: - Public Properties
        let width: CGFloat
        let metrics: FontMetrics
        private(set) var count = 0
        private(set) var longestLine: CGFloat = 0

        // MARK: - Private Properties
        private var currentLine: CGFloat = 0

        // MARK: - Initializers
        init(width: CGFloat, metrics: FontMetrics) {
            self.width = width
            self.metrics = metrics
        }

        // MARK: - Methods
        mutating func add(_ text: String, scale: CGFloat = 1) {
            var statistics = TextStatistics()
            statistics.add(text)
            currentLine += CGFloat(statistics.length - statistics.wideLength) * metrics.averageAdvance * scale
                + CGFloat(statistics.wideLength) * metrics.pointSize
        }

        mutating func endLine() {
            if currentLine <= width {
                count += 1
                longestLine = max(longestLine, currentLine)
            } else {
                let usable = max(metrics.pointSize, width - charactersLostPerLine * metrics.averageAdvance)
                count += Int((currentLine / usable).rounded(.up))
                longestLine = width
            }
            currentLine = 0
        }
    }

    // MARK: - Public Properties
    let style: ResolvedStyle
    let attachmentSizes: AttachmentSizes

    // MARK: - Private Properties
    /// The space left at the end of a wrapped line, in average characters, because the next word did not fit there.
    ///
    /// Found by comparing estimates with the layouts of real documents, see `LayoutMeasurements`.
    private static let charactersLostPerLine: CGFloat = 4

    // MARK: - Methods
    func estimate(_ key: UnitKey) -> Estimate {
        let (content, width) = (key.identity.content, key.width)
        switch content {
        case let .paragraph(inlines):
            return text(inlines, metrics: style.bodyMetrics, width: width, attachments: content.attachmentSources(style: style))
        case let .heading(level, inlines):
            let metrics = style.headingMetrics(level: level)
            return text(inlines, metrics: metrics, width: width, attachments: content.attachmentSources(style: style))
        case let .code(chunk):
            // Not an estimate, because all lines have the same height and do not wrap.
            let lineCount = chunk.code.utf8.count { $0 == UInt8(ascii: "\n") } + 1
            return Estimate(
                size: CGSize(width: width, height: CGFloat(lineCount) * style.codeLineHeight),
                firstBaseline: style.codeMetrics.ascent,
            )
        case let .html(html):
            var lines = LineCounter(width: width, metrics: style.codeMetrics)
            for line in html.split(separator: "\n", omittingEmptySubsequences: false) {
                lines.add(String(line))
                lines.endLine()
            }
            return estimate(lines, metrics: style.codeMetrics)
        case let .table(chunk):
            return key.identity.table.map { table(chunk, format: $0) } ?? unmeasuredTable(chunk, width: width)
        case let .math(latex):
            return text(
                [.math(latex)],
                metrics: style.bodyMetrics,
                width: width,
                attachments: content.attachmentSources(style: style),
            )
        case .thematicBreak:
            return Estimate(size: CGSize(width: 0, height: RuleUnitContent.height(in: style.style.theme)), firstBaseline: 0)
        }
    }

    /// Without the width of the columns, nobody knows which cells need several lines.
    private func unmeasuredTable(_ chunk: MarkdownSegment.TableChunk, width: CGFloat) -> Estimate {
        let appearance = style.style.tableStyle.cellAppearance(configuration: MarkdownTableCellConfiguration(
            row: 1,
            column: 0,
            table: MarkdownTableConfiguration(rowCount: chunk.rows.count, columnCount: chunk.alignments.count),
            alignment: chunk.alignments.first ?? nil,
        ))
        let metrics = style.bodyMetrics
        let rowHeight = (metrics.lineHeight + appearance.padding.top + appearance.padding.bottom).rounded(.up)
        return Estimate(
            size: CGSize(width: width, height: CGFloat(chunk.rows.count) * rowHeight),
            firstBaseline: appearance.padding.top + metrics.ascent,
        )
    }

    private func table(_ chunk: MarkdownSegment.TableChunk, format: TableFormat) -> Estimate {
        var measurer = TableTextMeasurer(attachmentSizes: attachmentSizes)
        var height = (format.isFirst ? format.borderSpace : 0) + (format.isLast ? format.borderSpace : 0)
        for (row, cells) in chunk.rows.enumerated() {
            let heights = cells.enumerated().map { column, cell in
                let cellFormat = format.cell(row: row, column: column)
                let metrics = cellFormat.textStyle.bodyMetrics
                let width = format.columnWidths[column] - cellFormat.horizontalPadding
                let needed = measurer.measure(cell, format: cellFormat).width
                let usable = max(metrics.pointSize, width - Self.charactersLostPerLine * metrics.averageAdvance)
                let lineCount = needed <= width ? 1 : (needed / usable).rounded(.up)
                let spacing = (lineCount - 1) * style.style.lineSpacing
                return (lineCount * metrics.lineHeight + spacing).rounded(.up) + cellFormat.verticalPadding
            }
            height += format.separator(aboveRow: row).space + (heights.max() ?? 0).rounded(.up)
        }
        let first = format.cells.first
        return Estimate(
            size: CGSize(width: format.width, height: height),
            firstBaseline: format.borderSpace + (first.map { $0.padding.top + $0.textStyle.bodyMetrics.ascent } ?? 0),
        )
    }

    private func text(
        _ inlines: [MarkdownInline],
        metrics: FontMetrics,
        width: CGFloat,
        attachments: [UnitAttachment.Source],
    ) -> Estimate {
        var lines = LineCounter(width: width, metrics: metrics)
        inlines.forEachText { text, isCode in
            if let text {
                lines.add(text, scale: isCode ? style.codeMetrics.averageAdvance / style.bodyMetrics.averageAdvance : 1)
            } else {
                lines.endLine()
            }
        }
        lines.endLine()
        var result = estimate(lines, metrics: metrics)
        let theme = style.style.theme.image
        let lineHeight = inlines.containsOnlyImages ? nil : metrics.lineHeight
        for source in attachments {
            guard let attachment = attachmentSizes[source] else { continue }
            var size = attachment.size
            if case .image = source {
                size = theme.size(for: attachment, width: width, lineHeight: lineHeight)
            }
            result.size.height += max(0, size.height - metrics.lineHeight)
        }
        return result
    }

    private func estimate(_ lines: LineCounter, metrics: FontMetrics) -> Estimate {
        let spacing = CGFloat(max(0, lines.count - 1)) * style.style.lineSpacing
        return Estimate(
            size: CGSize(
                width: lines.longestLine.rounded(.up),
                height: (CGFloat(max(1, lines.count)) * metrics.lineHeight + spacing).rounded(.up),
            ),
            firstBaseline: metrics.ascent,
        )
    }
}
#endif
