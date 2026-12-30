#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct LayoutTextTests {
    @Test(
        "Every unit contains exactly the text of its segment",
        arguments: TestDocuments.all + [TestDocuments.long(paragraphs: 60)],
    )
    func everyUnitContainsExactlyTheTextOfItsSegment(source: String) {
        let request = LayoutRequest(source)
        let layout = LayoutEngine.isolated().finishedLayout(request)
        let text = request.document.text as NSString

        #expect(layout.units.count == request.document.segments.count)
        for unit in layout.units {
            let expected = text.substring(with: unit.segment.textRange)
            if let table = unit.content as? TableUnitContent {
                #expect(table.cells.map(\.text.text.string.string) == expected.components(separatedBy: ["\t", "\n"]))
                for cell in table.cells {
                    #expect((expected as NSString).substring(with: cell.range) == cell.text.text.string.string)
                }
                continue
            }
            guard let content = unit.content as? TextUnitContent else {
                #expect(expected.isEmpty)
                continue
            }
            #expect(content.text.string.string == expected)
            #expect(content.text.string.length == unit.segment.textRange.length)
        }
    }

    @Test("Combines bold, italic and code for system and custom fonts", arguments: [
        Font.system(size: 17), .system(size: 17, design: .serif), .custom("Georgia", size: 17), .custom("Menlo", size: 17),
    ])
    func combinesBoldItalicAndCodeForSystemAndCustomFonts(font: Font) throws {
        let content = try content(of: "plain **bold *both* `code`** *italic*", style: RenderStyle(font: font))
        #expect(traits(of: "plain", in: content) == [])
        #expect(traits(of: "bold", in: content) == .traitBold)
        #expect(traits(of: "both", in: content) == [.traitBold, .traitItalic])
        #expect(traits(of: "italic", in: content) == .traitItalic)
        #expect(traits(of: "code", in: content)?.isSuperset(of: [.traitBold, .traitMonoSpace]) == true)
    }

    #if os(macOS)
    @Test("Imitates bold and italic if the font has no such faces")
    func imitatesBoldAndItalicIfTheFontHasNoSuchFaces() throws {
        let content = try content(of: "plain **bold** *italic*", style: RenderStyle(font: .custom("Papyrus", size: 17)))
        #expect(attribute(.strokeWidth, of: "plain", in: content) == nil)
        #expect(attribute(.strokeWidth, of: "bold", in: content) as? Int == -3)
        let italic = try #require(attribute(.font, of: "italic", in: content) as? PlatformFont)
        #expect(CTFontGetMatrix(italic as CTFont).c > 0)
    }
    #endif

    @Test("Heading sizes are relative to the body font")
    func headingSizesAreRelativeToTheBodyFont() throws {
        let style = RenderStyle(font: .custom("Georgia", size: 20))
        for (level, scale) in style.theme.headings.scales.enumerated() {
            let content = try content(of: "\(String(repeating: "#", count: level + 1)) Title", style: style)
            let font = try #require(attribute(.font, of: "Title", in: content) as? PlatformFont)
            #expect(abs(font.pointSize - 20 * scale) < 0.01)
            #expect(CTFontCopyFamilyName(font as CTFont) as String == "Georgia")
        }
    }

    @Test("Links keep their destination and range, including nested formatting")
    func linksKeepTheirDestinationAndRange() throws {
        let content = try content(of: "Go [to *this* `page`](https://example.com/a) or <https://example.com/b>")
        #expect(content.links() == [
            UnitLink(destination: "https://example.com/a", range: NSRange(location: 3, length: 12)),
            UnitLink(destination: "https://example.com/b", range: NSRange(location: 19, length: 21)),
        ])
    }

    @Test("Subscripts and superscripts are smaller and moved, also within each other")
    func subscriptsAndSuperscriptsAreSmallerAndMoved() throws {
        let content = try content(of: "a <sub>b</sub> <sup>c <sup>d <sup>e</sup></sup></sup> f[^1]\n\n[^1]: g")
        func size(_ text: String) throws -> CGFloat {
            try #require(attribute(.font, of: text, in: content) as? PlatformFont).pointSize
        }
        func offset(_ text: String) -> CGFloat {
            attribute(.baselineOffset, of: text, in: content) as? CGFloat ?? 0
        }
        #expect(try size("b") < size("a") && size("b") == size("c") && size("d") < size("c") && size("e") == size("d"))
        #expect(offset("a") == 0 && offset("b") < 0 && offset("c") > 0 && offset("d") > offset("c") && offset("f") == 0)
        #expect(try size("1") == size("c") && offset("1") == offset("c"))
    }

    @Test("Subscripts and superscripts hardly change the height of a line")
    func subscriptsAndSuperscriptsHardlyChangeTheHeightOfALine() throws {
        let height = try content(of: "Text").size.height
        #expect(try content(of: "Text<sup>2</sup>").size.height == height)
        #expect(try content(of: "Text<sub>2</sub>").size.height <= height + 2)
    }

    @Test("Underlined text stays underlined within links, and keys look like code")
    func underlinedTextStaysUnderlinedWithinLinks() throws {
        let content = try content(of: "plain <u>one [two](https://example.com)</u> <kbd>Cmd</kbd>")
        #expect(attribute(.underlineStyle, of: "plain", in: content) == nil)
        #expect(attribute(.underlineStyle, of: "one", in: content) != nil)
        #expect(attribute(.underlineStyle, of: "two", in: content) != nil)
        #expect(content.text.codeSpans.map(\.range) == [NSRange(location: 14, length: 3)])
    }

    @Test("The text decides about the writing direction, and code never does")
    func theTextDecidesAboutTheWritingDirection() {
        func directions(_ source: String, _ default: LayoutDirection) -> [Bool] {
            var style = RenderStyle()
            style.layoutDirection = `default`
            return LayoutEngine.isolated().finishedLayout(LayoutRequest(source, style: style)).units
                .map(\.key.identity.isRightToLeft)
        }
        #expect(directions("Hello", .leftToRight) == [false])
        #expect(directions("Hello", .rightToLeft) == [false])
        #expect(directions("SwiftUI هي واجهة برمجة", .leftToRight) == [true])
        #expect(directions("- مرحبا بالعالم\n- `code`\n\nHello", .leftToRight) == [true, true, false])
        #expect(directions("123\n\n```\ncode\n```", .rightToLeft) == [true, true])
        #expect(directions("The word שלום in English", .leftToRight) == [false])
    }

    // MARK: Helpers
    private func content(of source: String, style: RenderStyle = RenderStyle()) throws -> TextUnitContent {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, style: style))
        return try #require(layout.units.first?.content as? TextUnitContent)
    }

    private func attribute(_ key: NSAttributedString.Key, of text: String, in content: TextUnitContent) -> Any? {
        let range = (content.text.string.string as NSString).range(of: text)
        guard range.location != NSNotFound else { return nil }
        return content.text.string.attribute(key, at: range.location, effectiveRange: nil)
    }

    private func traits(of text: String, in content: TextUnitContent) -> CTFontSymbolicTraits? {
        guard let font = attribute(.font, of: text, in: content) as? PlatformFont else { return nil }
        let relevant: CTFontSymbolicTraits = text == "code" ? [.traitBold, .traitMonoSpace] : [.traitBold, .traitItalic]
        return CTFontGetSymbolicTraits(font as CTFont).intersection(relevant)
    }
}
#endif
