#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct CodeBlockLayoutTests {
    private typealias Header = MarkdownCodeBlockAppearance.Header

    /// A style whose colors and distances can be chosen.
    private struct TestStyle: MarkdownCodeBlockStyle {
        // MARK: - Public Properties
        var padding: CGFloat = 12
        var color: Color?
        var background = Color.gray
        var header: Header? = Header()

        // MARK: - Methods
        func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
            MarkdownCodeBlockAppearance(background: background, padding: EdgeInsets(padding), textColor: color, header: header)
        }
    }

    // MARK: - Private Properties
    private let engine = LayoutEngine.isolated()

    // MARK: - Methods
    private func style(_ codeBlockStyle: any MarkdownCodeBlockStyle) -> RenderStyle {
        var style = RenderStyle(font: .system(size: 17))
        style.codeBlockStyle = codeBlockStyle
        return style
    }

    private func layout(_ source: String, _ codeBlockStyle: any MarkdownCodeBlockStyle = .automatic) -> DocumentLayout {
        engine.finishedLayout(LayoutRequest(source, style: style(codeBlockStyle)))
    }

    private func languages(_ layout: DocumentLayout) -> [String] {
        layout.decorations.compactMap { if case let .codeLanguage(name, _) = $0.kind { name } else { nil } }
    }

    // MARK: Header
    @Test("The header lies between the top of the block and the code, and is not a part of the text")
    func theHeaderLiesAboveTheCode() throws {
        let layout = layout("```swift\nlet a = 1\n```")
        let background = try #require(layout.decorations.first { $0.kind.isCodeBackground }).frame
        #expect(background.origin == .zero && background.height == layout.size.height)
        #expect(languages(layout) == ["Swift"])
        for decoration in layout.decorations where !decoration.kind.isCodeBackground {
            #expect(background.contains(decoration.frame) && decoration.frame.maxY <= layout.units[0].frame.minY)
        }
        #expect(MarkdownDocument(parsing: "```swift\nlet a = 1\n```").text == "let a = 1")
    }

    @Test("There is no header if there is nothing to show in it")
    func emptyHeadersAreLeftOut() {
        #expect(layout("```swift\na\n```", .plain).units[0].frame.minY == 12)
        let onlyLanguage = TestStyle(header: Header(showsCopyButton: false))
        #expect(layout("```\na\n```", onlyLanguage).units[0].frame.minY == 12)
        #expect(layout("```swift\na\n```", onlyLanguage).units[0].frame.minY > 12)
        let nothing = TestStyle(header: Header(showsLanguage: false, showsCopyButton: false))
        #expect(layout("```swift\na\n```", nothing).units[0].frame.minY == 12)
    }

    @Test("Only the first part of a long block has a header, whose button stands for the whole block")
    func longBlocksHaveOneHeader() {
        let code = (0 ..< 200).map(String.init).joined(separator: "\n")
        let layout = layout("```swift\n\(code)\n```")
        #expect(layout.units.count > 2 && languages(layout).count == 1)
        #expect(zip(layout.units, layout.units.dropFirst()).allSatisfy { $0.frame.maxY == $1.frame.minY })
    }

    @Test("Known languages have their name, unknown ones are shown as they are written", arguments: [
        ("swift", ["Swift"]), ("cpp", ["C++"]), ("JSON", ["JSON"]), ("brainfuck", ["brainfuck"]), ("", []),
    ])
    func showsTheLanguage(fence: String, expected: [String]) {
        #expect(languages(layout("```\(fence)\na\n```")) == expected)
    }

    @Test("A long language never reaches the button, and everything is mirrored for right-to-left text")
    func theLanguageLeavesSpaceForTheButton() throws {
        let source = "```\(String(repeating: "long", count: 40))\na\n```"
        var mirrored = style(.automatic)
        mirrored.layoutDirection = .rightToLeft
        let leftToRight = layout(source)
        let rightToLeft = engine.finishedLayout(LayoutRequest(source, style: mirrored))
        for (first, second) in zip(leftToRight.decorations, rightToLeft.decorations) {
            #expect(first.kind == second.kind && abs(first.frame.minX - (360 - second.frame.maxX)) < 0.01)
        }
        let language = try #require(leftToRight.decorations.first { if case .codeLanguage = $0.kind { true } else { false } })
        let button = leftToRight.decorations.first { $0.kind.isCopyButton }
        #expect((button != nil) == CodeBlockMetrics.canCopy)
        #expect(language.frame.maxX <= button?.frame.minX ?? 348)
    }

    // MARK: Style
    @Test("Every edge can have another distance, and the sides are mirrored for right-to-left text", arguments: [
        LayoutDirection.leftToRight, .rightToLeft,
    ])
    func everyEdgeCanHaveItsOwnDistance(direction: LayoutDirection) throws {
        struct UnevenStyle: MarkdownCodeBlockStyle {
            func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
                let padding = EdgeInsets(top: 10, leading: 20, bottom: 30, trailing: 40)
                return MarkdownCodeBlockAppearance(background: .gray, padding: padding, header: nil)
            }
        }
        let source = "```\n" + String(repeating: "wide ", count: 100) + "\n```"
        var style = style(UnevenStyle())
        style.layoutDirection = direction
        let layout = engine.finishedLayout(LayoutRequest(source, style: style))
        let unit = layout.units[0]
        #expect(unit.frame.minX == (direction == .leftToRight ? 20 : 40) && unit.frame.width == 300)
        #expect(unit.frame.minY == 10 && layout.size.height == unit.frame.maxY + 30)
        // Long lines are cut off at the edges of the background.
        #expect(unit.visibleFrame.minX == 0 && unit.visibleFrame.maxX == 360)
        #expect(try #require(layout.wideContent(ofUnitAt: 0)).frame == CGRect(origin: .zero, size: layout.size))
    }

    @Test("A style sees the language as it is written")
    func theStyleSeesTheLanguage() {
        struct LanguageStyle: MarkdownCodeBlockStyle {
            func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
                MarkdownCodeBlockAppearance(
                    cornerRadius: 0,
                    padding: EdgeInsets(configuration.language == "sh" ? 30 : 5),
                    header: nil,
                )
            }
        }
        let layout = layout("```sh\na\n```\n\n```swift\na\n```\n\n```\na\n```", LanguageStyle())
        #expect(layout.units.map(\.frame.minX) == [30, 5, 5])
    }

    @Test("Another style only moves the code, whose text is not laid out again")
    func otherStylesKeepTheText() {
        let source = "```swift\nlet a = 1\n```"
        let first = layout(source)
        let count = engine.cache.statistics.layouts
        let second = layout(source, TestStyle(padding: 40, color: .red, background: .blue))
        #expect(engine.cache.statistics.layouts == count)
        #expect(first.units[0].content === second.units[0].content)
        #expect(second.units[0].frame.minX == 40)
    }

    @Test("The theme only sets the look of the automatic style")
    func theThemeSetsTheAutomaticStyle() {
        var style = style(.automatic)
        style.theme.codeBlock.padding = EdgeInsets(25)
        #expect(engine.finishedLayout(LayoutRequest("```\na\n```", style: style)).units[0].frame.minX == 25)
        style.codeBlockStyle = TestStyle()
        #expect(engine.finishedLayout(LayoutRequest("```\na\n```", style: style)).units[0].frame.minX == 12)
    }

    // MARK: Colors
    private func image(of layout: DocumentLayout) -> TestImage {
        TestImage(size: layout.size, background: CGColor(gray: 1, alpha: 1)) { context in
            layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: .test)
        }
    }

    private func isRed(red: UInt8, green: UInt8, blue: UInt8, alpha _: UInt8) -> Bool {
        red > 200 && green < 60 && blue < 60
    }

    @Test("Blocks with different colors share their text")
    func sharedTextHasDifferentColors() {
        let source = "```\nxxxx\n```"
        let red = layout(source, TestStyle(color: Color(red: 1, green: 0, blue: 0), background: .white))
        let plain = layout(source, TestStyle(background: .white))
        #expect(red.units[0].content === plain.units[0].content)
        let bounds = image(of: red).bounds(where: isRed)
        #expect(red.units[0].frame.contains(bounds))
        #expect(image(of: plain).bounds(where: isRed).isNull)
        #expect(image(of: red).bounds(where: isRed) == bounds)
    }

    /// Finding the colors can take a while, and nothing should move when they are known.
    @Test("Parts of the code can get other colors at any time without a layout")
    func highlightsParts() {
        var layout = layout("```swift\nlet xxxx = 1\n```", TestStyle(color: .black, background: .white))
        let count = engine.cache.statistics.layouts
        let before = layout.units[0]
        #expect(image(of: layout).bounds(where: isRed).isNull)

        let word = (before.segment.renderedCode as NSString).range(of: "xxxx")
        var syntaxColors = MarkdownSyntaxColors.plain
        syntaxColors.function = Color(red: 1, green: 0, blue: 0)
        layout.setCodeColors(
            CodeColors(
                base: before.codeColors?.base,
                palette: SyntaxPalette(syntaxColors),
                tokens: [MarkdownSyntaxToken(word, kind: .function)],
            ),
            at: 0,
        )
        let expected = layout.textRects(for: word).reduce(CGRect.null) { $0.union($1) }
        let highlighted = image(of: layout).bounds(where: isRed)
        #expect(!highlighted.isNull && expected.insetBy(dx: -1, dy: -1).contains(highlighted))
        #expect(highlighted.width > expected.width * 0.8)
        #expect(engine.cache.statistics.layouts == count && layout.units[0].frame == before.frame)

        layout.setCodeColors(before.codeColors, at: 0)
        #expect(image(of: layout).bounds(where: isRed).isNull)
    }
}

extension MarkdownSegment {
    fileprivate var renderedCode: String {
        if case let .code(chunk) = content { chunk.code } else { "" }
    }
}
#endif
