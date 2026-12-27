#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore

/// Predicts the size of units that are not laid out yet, so scroll bars and positions are close to the final ones.
struct HeightEstimator {
    struct Estimate {
        var size: CGSize
        var firstBaseline: CGFloat
    }

    /// The space left at the end of a wrapped line, in average characters, because the next word did not fit there.
    ///
    /// Found by comparing estimates with the layouts of real documents, see `LayoutMeasurements`.
    private static let charactersLostPerLine: CGFloat = 4

    let style: ResolvedStyle
    let attachmentSizes: AttachmentSizes

    func estimate(_ content: MarkdownSegment.Content, width: CGFloat) -> Estimate {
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
        case let .table(table):
            var lines = LineCounter(width: width, metrics: style.bodyMetrics)
            for row in [table.header] + table.rows {
                for cell in row {
                    cell.forEachText { text, _ in lines.add(text ?? " ") }
                    lines.add("    ")
                }
                lines.endLine()
            }
            return estimate(lines, metrics: style.bodyMetrics)
        case let .math(latex):
            return text(
                [.math(latex)],
                metrics: style.bodyMetrics,
                width: width,
                attachments: content.attachmentSources(style: style),
            )
        case .thematicBreak:
            return Estimate(size: CGSize(width: 0, height: RuleUnitContent.height), firstBaseline: 0)
        }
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
                size = theme.size(for: attachment.isLoading ? theme.placeholderSize : size, width: width, lineHeight: lineHeight)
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

    /// Adds up the width of characters and counts the lines they fill.
    private struct LineCounter {
        let width: CGFloat
        let metrics: FontMetrics
        private(set) var count = 0
        private(set) var longestLine: CGFloat = 0
        private var currentLine: CGFloat = 0

        init(width: CGFloat, metrics: FontMetrics) {
            self.width = width
            self.metrics = metrics
        }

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
}
#endif
