#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownCore

/// A part of the text that does not have its final appearance yet.
struct Reveal {
    /// UTF-16 offsets, see ``DrawingEnvironment/reveals``.
    var range: Range<Int>
    var appearance: MarkdownStreamingAppearance
}

/// Remembers when the parts of a growing document arrived.
///
/// A view creates it with the text that is already there, which is not animated. It redraws the units in
/// ``activeRange(at:)`` for every frame until there is none, and once more to show the final appearance.
struct RevealTimeline: Sendable {
    private struct Part {
        var range: Range<Int>
        let start: TimeInterval
    }

    var animation: any MarkdownStreamingAnimation
    private var segments: [MarkdownSegment]
    private var parts: [Part] = []

    init(showing document: MarkdownDocument, animation: any MarkdownStreamingAnimation) {
        self.animation = animation
        self.segments = document.segments
    }

    /// Starts to reveal the text that is new in a document.
    ///
    /// Text that was visible before never starts again, even if it moves or gets another formatting.
    mutating func update(to document: MarkdownDocument, at time: TimeInterval) {
        let change = Change(from: segments, to: document.segments)
        segments = document.segments
        parts.removeAll { time - $0.start >= animation.duration }
        parts = parts.flatMap { part in
            let before = part.range.clamped(to: -1 ..< max(-1, change.new.lowerBound))
            let after = part.range.clamped(to: change.oldEnd ..< Int.max)
            return [
                before,
                change.new.upperBound + after.lowerBound - change.oldEnd
                    ..< change.new.upperBound + after.upperBound - change.oldEnd,
            ]
            .filter { !$0.isEmpty }
            .map { Part(range: $0, start: part.start) }
        }
        if animation.duration > 0, !change.new.isEmpty {
            parts.append(Part(range: change.new, start: time))
        }
    }

    /// The part of the text that has to be redrawn, or `nil` if everything has its final appearance.
    func activeRange(at time: TimeInterval) -> Range<Int>? {
        let active = parts.filter { time - $0.start < animation.duration }.map(\.range)
        guard let lower = active.map(\.lowerBound).min(), let upper = active.map(\.upperBound).max() else { return nil }
        return max(0, lower) ..< max(0, upper)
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
    private struct Change {
        /// The range in the new text that was not there before.
        ///
        /// If whole segments are new, it starts with the line break before them. A document that was empty has none, so
        /// the range starts at -1. This tells apart whether a segment without text is new or was there already.
        let new: Range<Int>
        /// Where the text continues in the old version after the difference.
        let oldEnd: Int

        init(from old: [MarkdownSegment], to new: [MarkdownSegment]) {
            // Comparing is fast, because unchanged segments share their storage.
            let limit = min(old.count, new.count)
            var prefix = 0
            while prefix < limit, old[prefix].content == new[prefix].content {
                prefix += 1
            }
            // Footnotes stay at the end while the text above them grows.
            var suffix = 0
            while suffix < limit - prefix, old[old.count - suffix - 1].content == new[new.count - suffix - 1].content {
                suffix += 1
            }

            let oldEnd = Self.end(of: old, without: suffix)
            let end = Self.end(of: new, without: suffix)
            var start = Self.end(of: new, without: new.count - prefix)
            if prefix < old.count - suffix, prefix < new.count - suffix {
                // Whole characters are compared, because an emoji can grow by receiving more code units.
                let common = zip(old[prefix].content.renderedText, new[prefix].content.renderedText).prefix { $0 == $1 }
                start = new[prefix].textRange.location + common.reduce(0) { $0 + $1.1.utf16.count }
            }
            self.new = min(start, end) ..< end
            self.oldEnd = oldEnd
        }

        private static func end(of segments: [MarkdownSegment], without count: Int) -> Int {
            segments.dropLast(count).last.map { NSMaxRange($0.textRange) } ?? -1
        }
    }
}

extension MarkdownSegment.Content {
    fileprivate var renderedText: String {
        switch self {
        case let .paragraph(inlines), let .heading(_, inlines): inlines.renderedText
        case let .code(chunk): chunk.code
        case let .table(table): table.renderedText
        case .math: MarkdownInline.attachmentCharacter
        case let .html(html): html
        case .thematicBreak: ""
        }
    }
}

extension [Reveal] {
    /// The parts inside of a segment, relative to its beginning.
    func relative(to segment: MarkdownSegment) -> [Reveal] {
        guard !isEmpty, let bounds = Range(segment.textRange) else { return [] }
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
