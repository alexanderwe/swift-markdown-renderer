#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI

/// The highlights of a document, prepared for finding those in a small part of it.
struct HighlightList {
    /// Identifies a list. Two lists with the same highlights can have different versions.
    typealias Version = UUID

    // MARK: - Public Properties
    static let empty = HighlightList([])

    let version = Version()

    var isEmpty: Bool { highlights.isEmpty }

    // MARK: - Private Properties
    /// Sorted by the beginning of their ranges.
    private let highlights: [(highlight: MarkdownHighlight, order: Int)]
    /// The end of the range that reaches furthest, for every highlight and those before it.
    private let ends: [Int]

    // MARK: - Initializers
    init(_ highlights: [MarkdownHighlight]) {
        self.highlights = highlights.enumerated()
            .filter { $0.element.range.location != NSNotFound && $0.element.range.location >= 0 && $0.element.range.length > 0 }
            .map { (highlight: $0.element, order: $0.offset) }
            .sorted { $0.highlight.range.location < $1.highlight.range.location }
        var end = 0
        self.ends = self.highlights.map { item in
            end = max(end, NSMaxRange(item.highlight.range))
            return end
        }
    }

    // MARK: - Methods
    /// The highlights that touch a segment, relative to its beginning and in their original order.
    func relative(to segment: MarkdownSegment) -> [UnitHighlight] {
        guard !isEmpty else { return [] }
        let range = segment.textRange
        let first = ends.partitioningIndex { $0 > range.location }
        let end = highlights.partitioningIndex { $0.highlight.range.location >= NSMaxRange(range) }
        guard first < end else { return [] }
        return highlights[first ..< end].sorted { $0.order < $1.order }.compactMap { item in
            let part = NSIntersectionRange(item.highlight.range, range)
            guard part.length > 0 else { return nil }
            return UnitHighlight(
                range: NSRange(location: part.location - range.location, length: part.length),
                appearance: item.highlight.appearance,
            )
        }
    }
}

/// The part of a highlight in a single segment.
struct UnitHighlight: Equatable {
    // MARK: - Public Properties
    /// The range relative to the beginning of the segment.
    let range: NSRange
    let appearance: MarkdownHighlightAppearance

    // MARK: - Private Properties
    private var sample: Path { appearance.shape.path(in: CGRect(x: 0, y: 0, width: 100, height: 20)) }

    // MARK: - Methods
    /// Shapes cannot be compared, but what they look like can.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.range == rhs.range && lhs.appearance.background == rhs.appearance.background
            && lhs.appearance.textColor == rhs.appearance.textColor && lhs.sample == rhs.sample
    }
}

extension [UnitHighlight] {
    /// The parts of the text that get a different color.
    var textColors: [TextColorSpan] {
        compactMap { highlight in
            highlight.appearance.textColor.map { TextColorSpan(range: highlight.range, color: PlatformColor($0)) }
        }
    }
}

extension [TextColorSpan] {
    /// The parts inside of a range, relative to its beginning.
    func relative(to range: NSRange) -> [TextColorSpan] {
        compactMap { span in
            let part = NSIntersectionRange(span.range, range)
            guard part.length > 0 else { return nil }
            return TextColorSpan(
                range: NSRange(location: part.location - range.location, length: part.length),
                color: span.color,
            )
        }
    }
}
#endif
