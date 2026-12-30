#if !os(watchOS)
import CoreGraphics
import CoreText
import Foundation
import MarkdownRendererCore

/// The space needed by the markers of lists and footnotes.
struct MarkerMetrics {
    // MARK: - Private Properties
    /// The largest number of every list with at least three digits. All items of a list are indented equally.
    private var largestNumbers: [MarkdownBlock.ID: Int] = [:]
    private let style: ResolvedStyle

    // MARK: - Initializers
    init(style: ResolvedStyle, segments: [MarkdownSegment]) {
        self.style = style
        for segment in segments {
            for case let .listItem(id, .number(number)?, _) in segment.containers where number > 99 {
                let list = MarkdownBlock.ID(path: id.path.dropLast())
                largestNumbers[list] = max(number, largestNumbers[list] ?? 0)
            }
        }
    }

    // MARK: - Methods
    /// The indentation at which a marker fits in front of the text.
    func indentation(for marker: MarkdownSegment.Marker?, item: MarkdownBlock.ID) -> CGFloat {
        guard let marker else { return 0 }
        var widest = marker
        if case let .number(number) = marker {
            // Room for two digits from the start, so the text does not move when a list reaches its tenth item.
            let largest = largestNumbers.isEmpty ? nil : largestNumbers[MarkdownBlock.ID(path: item.path.dropLast())]
            widest = .number(max(99, number, largest ?? 0))
        }
        return (Self.size(of: widest, style: style).width + Self.gap(style: style)).rounded(.up)
    }

    /// The distance between a marker and the text.
    static func gap(style: ResolvedStyle) -> CGFloat {
        (style.bodyMetrics.pointSize * 0.4).rounded()
    }

    static func size(of marker: MarkdownSegment.Marker, style: ResolvedStyle) -> CGSize {
        let metrics = style.bodyMetrics
        switch marker {
        case .bullet:
            let diameter = metrics.pointSize * 0.32
            return CGSize(width: diameter, height: diameter)
        case let .number(number):
            let digits = CGFloat(String(number).count)
            return CGSize(width: digits * style.digitAdvance + style.periodAdvance, height: metrics.ascent + metrics.descent)
        case .checkbox:
            let side = (metrics.pointSize * 0.9).rounded()
            return CGSize(width: side, height: side)
        }
    }

    /// The distance from the top of a marker to the baseline of the text.
    static func ascent(of marker: MarkdownSegment.Marker, style: ResolvedStyle) -> CGFloat {
        let metrics = style.bodyMetrics
        let height = size(of: marker, style: style).height
        return switch marker {
        // Centered on the lowercase letters, and on the uppercase letters.
        case .bullet: metrics.xHeight / 2 + height / 2
        case .checkbox: metrics.capHeight / 2 + height / 2
        case .number: metrics.ascent
        }
    }
}
#endif
