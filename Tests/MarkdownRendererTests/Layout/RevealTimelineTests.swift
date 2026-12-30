#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

struct RevealTimelineTests {
    /// Shows how far the animation is without any timing curve.
    private struct LinearAnimation: MarkdownStreamingAnimation {
        // MARK: - Public Properties
        let duration: TimeInterval = 1

        // MARK: - Methods
        func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
            MarkdownStreamingAppearance(
                opacity: configuration.progress,
                offset: CGSize(width: 0, height: configuration.lineHeight),
                scale: 0.5,
            )
        }
    }

    /// Returns the texts that are appearing after receiving several versions of a document, one every 0.1 seconds.
    private func revealed(_ versions: [String]) -> [String] {
        var document = MarkdownDocument(parsing: versions[0])
        var timeline = RevealTimeline(showing: document, animation: LinearAnimation())
        for (index, version) in versions.enumerated().dropFirst() {
            document = MarkdownDocument(parsing: version)
            timeline.update(to: document, at: Double(index) / 10)
        }
        let text = document.text as NSString
        return timeline.reveals(at: Double(versions.count - 1) / 10, lineHeight: 20, reducesMotion: false).map {
            text.substring(with: NSRange($0.range.clamped(to: 0 ..< text.length)))
        }
    }

    @Test("Only new text appears", arguments: [
        (["Hello"], []),
        (["", "Hello"], ["Hello"]),
        (["Hello", "Hello"], []),
        (["Hello", "Hello wor", "Hello world"], [" wor", "ld"]),
        (["One", "One\n\nTwo"], ["\nTwo"]),
        (["- One", "- One\n- Two", "- One\n- Two\n- Three"], ["\nTwo", "\nThree"]),
        (["Hello world", "Hello"], []),
    ])
    func onlyNewTextAppears(versions: [String], expected: [String]) {
        #expect(revealed(versions) == expected)
    }

    @Test("Text that is already visible does not appear again", arguments: [
        // The markup is closed later.
        (["Some **bold", "Some **bold**"], []),
        // A footnote that is defined later changes the text far above it.
        (["Text[^1] with an end\n\nMore", "Text[^1] with an end\n\nMore\n\n[^1]: Note"], ["1", "\nNote"]),
        // A paragraph becomes a heading.
        (["Title", "Title\n==="], []),
        // A footnote stays below the growing text.
        (["Text[^1]\n\n[^1]: Note", "Text[^1] more\n\n[^1]: Note"], [" more"]),
        (["Text[^1]\n\n[^1]: Note", "Text[^1]\n\nNew\n\n[^1]: Note"], ["\nNew"]),
        // An emoji receives more code units and is replaced as a whole.
        (["Hi 👩", "Hi 👩‍👩‍👧"], ["👩‍👩‍👧"]),
    ])
    func textThatIsAlreadyVisibleDoesNotAppearAgain(versions: [String], expected: [String]) {
        #expect(revealed(versions) == expected)
    }

    @Test("Text that moves keeps appearing")
    func textThatMovesKeepsAppearing() {
        let versions = ["Text[^1]", "Text[^1]\n\n[^1]: Note", "Text[^1] more\n\n[^1]: Note"]
        #expect(revealed(versions).contains { $0.hasSuffix("Note") })
        #expect(revealed(versions).contains(" more"))
    }

    @Test("The text of a streamed reply appears once", arguments: [1, 3, 7, 11, 50])
    func theTextOfAStreamedReplyAppearsOnce(chunkLength: Int) {
        for source in TestDocuments.all {
            var parser = MarkdownIncrementalParser()
            var timeline = RevealTimeline(showing: parser.provisionalDocument, animation: LinearAnimation())
            var remaining = source[...]
            var time = 0.0
            var appeared = 0
            while !remaining.isEmpty {
                parser.append(String(remaining.prefix(chunkLength)))
                remaining = remaining.dropFirst(chunkLength)
                // The previous part has its final appearance, so only the new one is counted.
                time += 1
                timeline.update(to: parser.provisionalDocument, at: time)
                appeared += timeline.activeRanges(at: time).reduce(0) { $0 + $1.count }
            }
            let length = parser.document.text.utf16.count
            // Markup that is still incomplete, such as the label of a footnote, is replaced when the rest arrives.
            #expect(appeared >= length && appeared <= length + length / 10)
        }
    }

    @Test("Every part has its own progress and ends after the duration")
    func everyPartHasItsOwnProgressAndEndsAfterTheDuration() {
        var timeline = RevealTimeline(showing: MarkdownDocument(parsing: "a"), animation: LinearAnimation())
        #expect(timeline.activeRanges(at: 0).isEmpty)
        timeline.update(to: MarkdownDocument(parsing: "ab"), at: 10)
        timeline.update(to: MarkdownDocument(parsing: "abc"), at: 10.5)
        #expect(timeline.reveals(at: 10.75, lineHeight: 20, reducesMotion: false).map(\.appearance.opacity) == [0.75, 0.25])
        #expect(timeline.activeRanges(at: 10.75) == [1 ..< 2, 2 ..< 3])
        #expect(timeline.reveals(at: 11.25, lineHeight: 20, reducesMotion: false).map(\.range) == [2 ..< 3])
        #expect(timeline.activeRanges(at: 11.25) == [2 ..< 3])
        #expect(timeline.reveals(at: 11.5, lineHeight: 20, reducesMotion: false).isEmpty)
        #expect(timeline.activeRanges(at: 11.5).isEmpty)
    }

    @Test("Reduced motion keeps only the opacity")
    func reducedMotionKeepsOnlyTheOpacity() throws {
        var timeline = RevealTimeline(showing: MarkdownDocument(parsing: ""), animation: LinearAnimation())
        timeline.update(to: MarkdownDocument(parsing: "a"), at: 0)
        let moving = try #require(timeline.reveals(at: 0.5, lineHeight: 20, reducesMotion: false).first)
        #expect(moving.appearance == MarkdownStreamingAppearance(
            opacity: 0.5, offset: CGSize(width: 0, height: 20), scale: 0.5,
        ))
        let reduced = try #require(timeline.reveals(at: 0.5, lineHeight: 20, reducesMotion: true).first)
        #expect(reduced.appearance == MarkdownStreamingAppearance(opacity: 0.5))
    }

    @Test("Without an animation nothing has to be redrawn")
    func withoutAnAnimationNothingHasToBeRedrawn() {
        var timeline = RevealTimeline(showing: MarkdownDocument(parsing: ""), animation: .identity)
        timeline.update(to: MarkdownDocument(parsing: "Text"), at: 0)
        #expect(timeline.activeRanges(at: 0).isEmpty)
        #expect(timeline.reveals(at: 0, lineHeight: 20, reducesMotion: false).isEmpty)
    }

    @Test("Built-in animations end with the final appearance")
    func builtInAnimationsEndWithTheFinalAppearance() {
        let animations: [any MarkdownStreamingAnimation] = [.identity, .fade, .fade(duration: 1), .rise, .rise(duration: 1)]
        for animation in animations {
            let end = animation.appearance(configuration: MarkdownStreamingAnimationConfiguration(progress: 1, lineHeight: 20))
            #expect(abs(end.opacity - 1) < 0.001 && abs(end.offset.height) < 0.001 && end.scale == 1)
        }
        #expect(FadeMarkdownStreamingAnimation.fade.appearance(configuration: MarkdownStreamingAnimationConfiguration(
            progress: 0,
            lineHeight: 20,
        )).opacity == 0)
    }

    @Test("A marker appears with the item it belongs to, even if the item is empty")
    func aMarkerAppearsWithTheItemItBelongsTo() {
        for source in ["- a", "---"] {
            var timeline = RevealTimeline(showing: MarkdownDocument(parsing: ""), animation: LinearAnimation())
            timeline.update(to: MarkdownDocument(parsing: source), at: 0)
            #expect(timeline.reveals(at: 0.5, lineHeight: 20, reducesMotion: false).appearance(ofSegmentAt: 0).opacity == 0.5)
        }
        var timeline = RevealTimeline(showing: MarkdownDocument(parsing: "Text\n\n- a\n-"), animation: LinearAnimation())
        timeline.update(to: MarkdownDocument(parsing: "Text\n\n- a\n- b"), at: 0)
        timeline.update(to: MarkdownDocument(parsing: "Text\n\n- a\n- b\n- c"), at: 0.25)
        let reveals = timeline.reveals(at: 0.5, lineHeight: 20, reducesMotion: false)
        #expect(["Text\n", "Text\na\n", "Text\na\nb\n"].map(\.utf16.count).map(reveals.appearance(ofSegmentAt:))
            .map(\.opacity) == [
                1,
                1,
                0.25,
            ])
    }
}
#endif
