#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore

/// A part of the text that does not have its final appearance yet.
struct Reveal {
    /// UTF-16 offsets, see ``DrawingEnvironment/reveals``.
    var range: Range<Int>
    var appearance: MarkdownStreamingAppearance
}

/// Remembers when the parts of a growing document arrived.
///
/// A view creates it with the text that is already there, which is not animated. It redraws the units that touch the
/// ``activeRanges(at:)`` for every frame until there are none, and once more to show the final appearance.
struct RevealTimeline: Sendable {
    private struct Part {
        var range: Range<Int>
        let start: TimeInterval
    }

    // MARK: - Public Properties
    var animation: any MarkdownStreamingAnimation

    // MARK: - Private Properties
    private var segments: [MarkdownSegment]
    private var parts: [Part] = []

    // MARK: - Initializers
    init(showing document: MarkdownDocument, animation: any MarkdownStreamingAnimation) {
        self.animation = animation
        self.segments = document.segments
    }

    // MARK: - Methods
    /// Starts to reveal the text that is new in a document.
    ///
    /// Text that was visible before never starts again, even if it moves or gets another formatting.
    mutating func update(to document: MarkdownDocument, at time: TimeInterval) {
        let change = Change(from: segments, to: document.segments)
        segments = document.segments
        parts.removeAll { time - $0.start >= animation.duration }
        parts = parts.flatMap { part in
            change.kept.compactMap { kept in
                let range = part.range.clamped(to: kept.range)
                guard !range.isEmpty else { return nil }
                return Part(range: range.lowerBound + kept.distance ..< range.upperBound + kept.distance, start: part.start)
            }
        }
        if animation.duration > 0 {
            parts += change.new.map { Part(range: $0, start: time) }
        }
    }

    /// The parts of the text that have to be redrawn. Empty if everything has its final appearance.
    func activeRanges(at time: TimeInterval) -> [Range<Int>] {
        parts.filter { time - $0.start < animation.duration }.map { max(0, $0.range.lowerBound) ..< max(0, $0.range.upperBound) }
    }

    /// The appearance of the new parts in the coordinates of ``MarkdownDocument/text``.
    func reveals(at time: TimeInterval, lineHeight: CGFloat, reducesMotion: Bool) -> [Reveal] {
        parts.compactMap { part in
            let progress = (time - part.start) / animation.duration
            guard progress < 1 else { return nil }
            var appearance = animation.appearance(configuration: MarkdownStreamingAnimationConfiguration(
                progress: max(0, progress),
                lineHeight: lineHeight,
            ))
            if reducesMotion {
                appearance.offset = .zero
                appearance.scale = 1
            }
            return appearance == .identity ? nil : Reveal(range: part.range, appearance: appearance)
        }
    }
}

extension RevealTimeline {
    /// The difference between two versions of a document.
    ///
    /// The range of a new segment starts with the line break before it. The first segment has none, so its range starts
    /// at -1. This tells apart whether a segment without text is new or was there already.
    private struct Change {
        // MARK: - Public Properties
        /// The ranges in the new text that were not there before.
        private(set) var new: [Range<Int>] = []
        /// The ranges in the old text that are still there, and how far they moved.
        private(set) var kept: [(range: Range<Int>, distance: Int)] = []

        // MARK: - Initializers
        init(from old: [MarkdownSegment], to new: [MarkdownSegment]) {
            // Usually only the end changes. Comparing the rest is fast, because unchanged segments share their storage.
            var index = 0
            while index < min(old.count, new.count), old[index].hasSameText(as: new[index]) {
                index += 1
            }
            if index > 0 {
                kept.append((-1 ..< NSMaxRange(old[index - 1].textRange), 0))
            }

            // A footnote that arrives late changes a number far above it, so the segments in between are compared one by one.
            let remaining = Dictionary(old[index...].map { ($0.id, $0) }) { first, _ in first }
            for segment in new[index...] {
                if let previous = remaining[segment.id] {
                    add(segment, replacing: previous)
                } else {
                    addNew(segment.textRange.location - 1 ..< NSMaxRange(segment.textRange))
                }
            }
        }

        // MARK: - Methods
        private mutating func add(_ segment: MarkdownSegment, replacing previous: MarkdownSegment) {
            let (start, end) = (segment.textRange.location, NSMaxRange(segment.textRange))
            let (previousStart, previousEnd) = (previous.textRange.location, NSMaxRange(previous.textRange))
            guard previous.content != segment.content else {
                return kept.append((previousStart - 1 ..< previousEnd, start - previousStart))
            }

            // Whole characters are compared, because an emoji can grow by receiving more code units.
            let old = Array(previous.content.renderedText)
            let new = Array(segment.content.renderedText)
            let prefix = zip(old, new).prefix { $0 == $1 }.count
            let suffix = zip(old.dropFirst(prefix).reversed(), new.dropFirst(prefix).reversed()).prefix { $0 == $1 }.count
            let prefixLength = new.prefix(prefix).utf16Length
            let suffixLength = new.suffix(suffix).utf16Length

            kept.append((previousStart - 1 ..< previousStart + prefixLength, start - previousStart))
            if suffixLength > 0 {
                kept.append((previousEnd - suffixLength ..< previousEnd, end - previousEnd))
            }
            addNew(start + prefixLength ..< end - suffixLength)
        }

        private mutating func addNew(_ range: Range<Int>) {
            guard !range.isEmpty else { return }
            if let last = new.last, last.upperBound == range.lowerBound {
                new[new.count - 1] = last.lowerBound ..< range.upperBound
            } else {
                new.append(range)
            }
        }
    }
}

extension Collection<Character> {
    fileprivate var utf16Length: Int {
        reduce(0) { $0 + $1.utf16.count }
    }
}

extension MarkdownSegment {
    fileprivate func hasSameText(as other: MarkdownSegment) -> Bool {
        textRange == other.textRange && content == other.content
    }
}

extension MarkdownSegment.Content {
    fileprivate var renderedText: String {
        switch self {
        case let .paragraph(inlines), let .heading(_, inlines): inlines.renderedText
        case let .code(chunk): chunk.code
        case let .table(chunk): chunk.renderedText
        case .math: MarkdownInline.attachmentCharacter
        case let .html(html): html
        case .thematicBreak: ""
        }
    }
}

extension [Reveal] {
    /// The parts inside of a segment, relative to its beginning.
    func relative(to segment: MarkdownSegment) -> [Reveal] {
        relative(to: segment.textRange)
    }

    /// The parts inside of a range, relative to its beginning.
    func relative(to range: NSRange) -> [Reveal] {
        guard !isEmpty, let bounds = Range(range) else { return [] }
        return compactMap { reveal in
            let range = reveal.range.clamped(to: bounds)
            guard !range.isEmpty else { return nil }
            return Reveal(
                range: range.lowerBound - bounds.lowerBound ..< range.upperBound - bounds.lowerBound,
                appearance: reveal.appearance,
            )
        }
    }

    /// The appearance of a character.
    func appearance(at offset: Int) -> MarkdownStreamingAppearance {
        first { $0.range.contains(offset) }?.appearance ?? .identity
    }

    /// The appearance of something that arrived together with the segment at an offset.
    ///
    /// The segment itself can be empty. The line break before it decides, because it belongs to the same part.
    func appearance(ofSegmentAt offset: Int) -> MarkdownStreamingAppearance {
        appearance(at: offset - 1)
    }
}

extension MarkdownStreamingAppearance {
    /// Applies the appearance to everything that is drawn afterwards.
    func apply(to context: CGContext, center: CGPoint) {
        context.setAlpha(min(max(opacity, 0), 1))
        context.translateBy(x: center.x + offset.width, y: center.y + offset.height)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -center.x, y: -center.y)
    }
}
#endif
