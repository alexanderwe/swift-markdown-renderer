#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

@MainActor
struct LayoutGeometryTests {
    @Test("Heights and baselines match a system text view", arguments: TestDocuments.all)
    func heightsAndBaselinesMatchASystemTextView(source: String) {
        for width in [200.0, 361.0] {
            let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: width))
            for unit in layout.units {
                guard let content = unit.content as? TextUnitContent, content.text.string.length > 0 else { continue }
                if case .code = unit.segment.content { continue }
                let reference = Self.referenceHeight(of: content.text.string, width: unit.key.width)
                // Units round up to whole points.
                #expect(content.size.height == reference.rounded(.up), "\(content.text.string.string)")
            }
        }
    }

    @Test("Text does not wrap at the width it asks for", arguments: [
        "Some words", "*Slanted words*", "`code`", "`code` and words", "Words and `code`", "`one` `two`",
        "- `code`\n- `code` and words",
        "> `code`", "Words  \n`code after a line break`", "`code before a line break`  \nWords", "`קוד`", "מילים `code` מילים",
        "`code` מילים", "[`linked code`](https://example.com)", "1. **`strong code`**",
    ])
    func textDoesNotWrapAtTheWidthItAsksFor(source: String) {
        for size in stride(from: 11.0, through: 40, by: 1) {
            for alignment in [TextAlignment.leading, .center, .trailing] {
                var style = RenderStyle(font: .system(size: size))
                style.alignment = alignment
                let natural = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 5000, style: style)).size
                let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: natural.width, style: style))
                #expect(natural.width < 1000 && layout.size.height == natural.height, "size \(size), \(alignment)")
            }
        }
    }

    @Test("Code has the same height as the sum of its lines", arguments: ["", "a", "a\n", "a\n\n", "\n\n", "a\nb\nc", "👩‍👩‍👧\n中文"])
    func codeHasTheSameHeightAsTheSumOfItsLines(code: String) throws {
        let request = LayoutRequest("```\n\(code)\n```")
        let layout = LayoutEngine.isolated().finishedLayout(request)
        let unit = try #require(layout.units.first)
        let lineHeight = try #require(layout.style).codeLineHeight
        let lineCount = request.document.text.utf8.count { $0 == UInt8(ascii: "\n") } + 1
        #expect(unit.frame.height == CGFloat(lineCount) * lineHeight)
    }

    @Test("The insertion point is equally high in all lines of code", arguments: ["a\nb", "a\nb\n", "a\n\n\n", "\n\n"])
    func theInsertionPointIsEquallyHighInAllLinesOfCode(code: String) throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("```\n\(code)\n```"))
        let content = try #require(layout.units.first?.content as? TextUnitContent)
        let lineHeight = content.text.emptyLineHeight
        let string = content.text.string.string as NSString
        for offset in 0 ... string.length {
            let line = string.substring(to: offset).utf8.count { $0 == UInt8(ascii: "\n") }
            let caret = content.caretRect(at: offset)
            #expect(caret.minY == CGFloat(line) * lineHeight, "line \(line)")
            #expect(caret.height == lineHeight, "line \(line)")
        }
    }

    @Test("The background of inline code does not touch the words around it", arguments: [
        "Some words `code that wraps` and more words after the code",
        "كلمات عربية طويلة `code that wraps` والمزيد من الكلمات",
        "كلمات عربية طويلة `كلمات عربية طويلة` والمزيد من الكلمات",
    ])
    func theBackgroundOfInlineCodeDoesNotTouchTheWordsAroundIt(source: String) throws {
        for width in stride(from: 90.0, through: 330, by: 8) {
            let content = try content(of: source, width: width)
            let span = try #require(content.text.codeSpans.first?.range)
            let length = content.text.string.length
            // The spaces next to the code are part of the gap.
            let words = content.textRects(for: NSRange(location: 0, length: span.location - 1))
                + content.textRects(for: NSRange(location: NSMaxRange(span) + 1, length: length - NSMaxRange(span) - 1))
            #expect(!content.codeBackgrounds.isEmpty)
            for background in content.codeBackgrounds {
                for word in words where min(word.maxY, background.rect.maxY) - max(word.minY, background.rect.minY) > 3 {
                    let gap = max(word.minX - background.rect.maxX, background.rect.minX - word.maxX)
                    // Less looks as if the background touched the word.
                    #expect(gap > 1.5, "\(width)")
                }
            }
        }
    }

    @Test("Positions survive the way to the screen and back", arguments: TestDocuments.all)
    func positionsSurviveTheWayToTheScreenAndBack(source: String) {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 240))
        for unit in layout.units {
            guard let content = unit.content as? TextUnitContent else { continue }
            let string = content.text.string.string as NSString
            var offset = 0
            while offset <= string.length {
                let caret = content.caretRect(at: offset)
                #expect(caret.height > 0)
                let hit = content.textOffset(closestTo: CGPoint(x: caret.midX, y: caret.midY))
                // Where the direction changes, two offsets share a position. So the positions are compared, not the offsets.
                let returned = content.caretRect(at: hit)
                #expect(abs(returned.midX - caret.midX) < 0.6, "\(string) at \(offset)")
                #expect(returned.minY == caret.minY, "\(string) at \(offset)")
                if offset < string.length {
                    offset = NSMaxRange(string.rangeOfComposedCharacterSequence(at: offset))
                } else {
                    break
                }
            }
        }
    }

    @Test("Hit testing never splits an emoji or a combining character")
    func hitTestingNeverSplitsAnEmojiOrACombiningCharacter() throws {
        let content = try content(of: "a👩‍👩‍👧b👍🏽c e\u{301}f")
        let string = content.text.string.string as NSString
        for x in stride(from: 0.0, through: content.size.width, by: 1) {
            let offset = content.textOffset(closestTo: CGPoint(x: x, y: 5))
            if offset < string.length {
                #expect(string.rangeOfComposedCharacterSequence(at: offset).location == offset)
            }
        }
    }

    @Test("Points outside of the text return the closest position")
    func pointsOutsideOfTheTextReturnTheClosestPosition() throws {
        let content = try content(of: "One line\\\nand another")
        #expect(content.textOffset(closestTo: CGPoint(x: -50, y: -50)) == 0)
        #expect(content.textOffset(closestTo: CGPoint(x: 1000, y: 5)) == 8)
        #expect(content.textOffset(closestTo: CGPoint(x: 1000, y: 1000)) == 20)
        #expect(try self.content(of: "- ").textOffset(closestTo: CGPoint(x: 5, y: 5)) == 0)
    }

    @Test("A point to the right of a line in a monospaced font returns its end")
    func pointsToTheRightOfMonospacedText() throws {
        // TextKit finds no character there, but only for some widths of the text.
        for length in 1 ... 40 {
            let html = "<\(String(repeating: "a", count: length))>"
            let content = try content(of: html, width: 2000)
            #expect(content.textOffset(closestTo: CGPoint(x: content.size.width + 50, y: 5)) == html.utf16.count)
        }
    }

    @Test("Selections have one area per line, and more only for mixed directions")
    func selectionsHaveOneAreaPerLine() throws {
        let plain = try content(of: "Some **bold** text and `code` that is long enough for several lines of text", width: 200)
        let all = plain.selectionRects(for: NSRange(location: 0, length: plain.text.string.length))
        #expect(all.count == Int((plain.size.height / plain.caretRect(at: 0).height).rounded()))
        #expect(all.dropLast().allSatisfy { $0.maxX == 200 })
        #expect(plain.selectionRects(for: NSRange(location: 3, length: 0)).isEmpty)
        #expect(plain.selectionRects(for: NSRange(location: 0, length: 9999)) == all)

        // The space added around the code at the end of a line does not leave a gap.
        for width in stride(from: 100.0, through: 300, by: 10) {
            let content = try content(of: "Some **bold** text and `code` that is long enough", width: width)
            let rects = content.selectionRects(for: NSRange(location: 0, length: content.text.string.length))
            #expect(Set(rects.map(\.minY)).count == rects.count)
        }

        // "bc" and the first letters of the Hebrew word are not next to each other.
        let mixed = try content(of: "abc שלום def")
        #expect(mixed.selectionRects(for: NSRange(location: 1, length: 5)).count == 2)
        #expect(mixed.selectionRects(for: NSRange(location: 0, length: 12)).count == 1)
    }

    @Test("Right-to-left text starts at the right edge")
    func rightToLeftTextStartsAtTheRightEdge() throws {
        let content = try content(of: "مرحبا بالعالم", width: 300)
        #expect(content.caretRect(at: 0).minX == 300)
        #expect(content.caretRect(at: 13).minX < 300)
        #expect(content.size.width < 200)
    }

    @Test("Positions agree with the drawn glyphs", arguments: [
        ("Some words that wrap, then a [HMH](https://example.com) and more words", TextAlignment.leading),
        ("`code` at the start [HMH](https://example.com) and more words", .leading),
        ("Some words that wrap, then a [HMH](https://example.com) and more words", .center),
        ("Some words that wrap, then a [HMH](https://example.com) and more words", .trailing),
        ("كلمات عربية طويلة تلتف على السطر [HMH](https://example.com) والمزيد", .leading),
        ("كلمات عربية [HMH](https://example.com) والمزيد", .center),
    ])
    func positionsAgreeWithTheDrawnGlyphs(source: String, alignment: TextAlignment) throws {
        var style = RenderStyle(font: .system(size: 17))
        style.alignment = alignment
        style.theme.text.linkColor = Color(red: 1, green: 0, blue: 0)
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 210, style: style))
        let content = try #require(layout.units.first?.content)
        let link = try #require(content.links().first)
        let ink = TestImage(size: CGSize(width: 210, height: content.size.height)) {
            content.draw(in: $0, dirtyRect: .infinite, environment: .test)
        }.bounds { $3 > 128 && $0 > 128 && $1 < 60 }

        let rects = content.textRects(for: link.range)
        #expect(rects.count == 1)
        #expect(abs(rects[0].minX - ink.minX) < 2.5 && abs(rects[0].maxX - ink.maxX) < 2.5, "\(rects[0]) \(ink)")
        #expect(rects[0].minY <= ink.minY && rects[0].maxY >= ink.maxY)
        // The first H is on the left, because Latin letters run to the right in all paragraphs.
        #expect(abs(content.caretRect(at: link.range.location + 1).minX - ink.minX - ink.width * 0.3) < 4)
        #expect(content.textOffset(closestTo: CGPoint(x: ink.midX + 2, y: ink.midY)) == link.range.location + 2)
        #expect(content.selectionRects(for: link.range) == rects)
    }

    @Test("Finds links at their position only")
    func findsLinksAtTheirPositionOnly() throws {
        let content = try content(of: "Go [here](https://example.com) now")
        let link = try #require(content.links().first)
        let rect = try #require(content.textRects(for: link.range).first)
        #expect(content.link(at: CGPoint(x: rect.midX, y: rect.midY)) == link)
        #expect(content.link(at: CGPoint(x: rect.minX - 4, y: rect.midY)) == nil)
        #expect(content.link(at: CGPoint(x: rect.maxX + 4, y: rect.midY)) == nil)
    }

    // MARK: Lines
    @Test("The line of a thematic break is as high as the theme says", arguments: [1, 4])
    func theThemeSetsTheHeightOfThematicBreaks(width: CGFloat) throws {
        var style = RenderStyle(font: .system(size: 17))
        style.theme.thematicBreak = MarkdownStroke(color: .red, width: width)
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("One\n\n---\n\nTwo", style: style))
        let line = try #require(layout.decorations.first)
        #expect(layout.decorations.count == 1 && line.frame.height == width && line.frame.width == layout.width)
        #expect(layout.units[2].frame.minY == line.frame.maxY + style.theme.blockSpacing)
        #expect(line.kind.solidArea(theme: style.theme)?.color == .red)
    }

    // MARK: Helpers
    private func content(of source: String, width: CGFloat = 360) throws -> TextUnitContent {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: width))
        return try #require(layout.units.first?.content as? TextUnitContent)
    }

    private static func referenceHeight(of string: NSAttributedString, width: CGFloat) -> CGFloat {
        #if canImport(UIKit)
        let view = UITextView(usingTextLayoutManager: true)
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.attributedText = string
        return view.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        #else
        let view = NSTextView(usingTextLayoutManager: true)
        view.textContainerInset = .zero
        view.textContainer?.lineFragmentPadding = 0
        view.textContainer?.size = CGSize(width: width, height: 0)
        view.textStorage?.setAttributedString(string)
        guard let manager = view.textLayoutManager, let range = manager.textContentManager?.documentRange else { return 0 }
        manager.ensureLayout(for: range)
        return manager.usageBoundsForTextContainer.height
        #endif
    }
}
#endif
