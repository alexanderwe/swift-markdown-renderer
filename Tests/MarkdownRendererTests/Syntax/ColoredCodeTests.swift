#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct ColoredCodeTests {
    // MARK: - Private Properties
    private nonisolated static let code = """
    let a = "é e\u{301} 漢字"\t// tab\t\tend
    \t\tx -> y != z === fi ffl

    שלום עולם let
    let مرحبا = "abc שלום 123"
      \u{FEFF}zero width\u{200B}space ａｂ
    """

    // MARK: - Methods
    private func layout(_ code: String = code) -> DocumentLayout {
        LayoutEngine.isolated().finishedLayout(LayoutRequest("```swift\n\(code)\n```", width: 600))
    }

    private func colors(_ tokens: [MarkdownSyntaxToken], _ color: Color, base: Color? = nil) -> CodeColors {
        var palette = MarkdownSyntaxColors.plain
        palette.keyword = color
        return CodeColors(base: base.map { PlatformColor($0) }, palette: SyntaxPalette(palette), tokens: tokens)
    }

    private func image(of layout: DocumentLayout, _ environment: DrawingEnvironment = .test) -> TestImage {
        TestImage(size: layout.size, background: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) { context in
            layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: environment)
        }
    }

    private func isRed(red: UInt8, green: UInt8, blue: UInt8, alpha _: UInt8) -> Bool {
        red > 180 && green < 90 && blue < 90
    }

    /// - Parameter tolerance: How much a value between 0 and 255 can differ. Emoji are pictures. On iOS, TextKit draws them at
    ///   a different fraction of a pixel.
    @Test("Colored code has exactly the same shape as code in one color", arguments: [(code, 3), ("\"👩‍👩‍👧 🇩🇪 a 👍🏽\"", 64)])
    func drawsTheSamePixels(_ code: String, tolerance: Int) {
        var layout = layout(code)
        // TextKit draws code without tokens. With a token in the same color, Core Text has to do the same.
        layout.setCodeColors(colors([], .black, base: .black), at: 0)
        let expected = image(of: layout)
        let everyWord = code.matches(of: /\w+/).map { match in
            MarkdownSyntaxToken(NSRange(match.range, in: code), kind: .keyword)
        }
        layout.setCodeColors(colors(everyWord, .black, base: .black), at: 0)
        let actual = image(of: layout)
        let different = zip(expected.pixels, actual.pixels).filter { abs(Int($0) - Int($1)) > tolerance }
        // Connected letters can differ a little where a token begins or ends.
        #expect(
            different.count < expected.pixels.count / 10000,
            "\(different.count) of \(expected.pixels.count) values are different",
        )
        #expect(!expected.bounds { red, _, _, _ in red < 50 }.isNull)
    }

    @Test("The color of a highlight replaces the one of the code")
    func highlightsWin() {
        var layout = layout("let value")
        let tokens = [MarkdownSyntaxToken(NSRange(location: 0, length: 9), kind: .keyword)]
        layout.setCodeColors(colors(tokens, Color(red: 1, green: 0, blue: 0)), at: 0)
        let value = NSRange(location: 4, length: 5)
        let unit = layout.units[0]
        let image = TestImage(size: layout.size, background: CGColor(red: 1, green: 1, blue: 1, alpha: 1)) { context in
            unit.draw(in: context, highlight: TextColorSpan(range: value, color: PlatformColor(Color(red: 0, green: 0, blue: 1))))
        }
        let blue = image.bounds { red, green, blue, _ in blue > 180 && red < 90 && green < 90 }
        let red = image.bounds(where: isRed)
        #expect(!blue.isNull && !red.isNull && red.maxX < blue.minX)
    }

    @Test("Later tokens win over earlier ones")
    func laterTokensWin() {
        var layout = layout("let value")
        var palette = MarkdownSyntaxColors.plain
        palette.string = Color(red: 1, green: 0, blue: 0)
        palette.escape = Color(red: 0, green: 0, blue: 1)
        layout.setCodeColors(CodeColors(palette: SyntaxPalette(palette), tokens: [
            MarkdownSyntaxToken(NSRange(location: 0, length: 9), kind: .string),
            MarkdownSyntaxToken(NSRange(location: 4, length: 5), kind: .escape),
        ]), at: 0)
        let red = image(of: layout).bounds(where: isRed)
        let word = layout.textRects(for: NSRange(location: 0, length: 3)).reduce(CGRect.null) { $0.union($1) }
        #expect(!red.isNull && word.insetBy(dx: -1, dy: -1).contains(red))
    }

    @Test("Code gets its colors while it is still appearing")
    func colorsAppearingCode() {
        var layout = layout("let value")
        let tokens = [MarkdownSyntaxToken(NSRange(location: 0, length: 9), kind: .keyword)]
        layout.setCodeColors(colors(tokens, Color(red: 1, green: 0, blue: 0)), at: 0)
        var environment = DrawingEnvironment.test
        environment.reveals = [Reveal(range: 4 ..< 9, appearance: MarkdownStreamingAppearance(opacity: 0))]
        let visible = layout.textRects(for: NSRange(location: 0, length: 4)).reduce(CGRect.null) { $0.union($1) }
        for _ in 0 ..< 2 {
            let red = image(of: layout, environment).bounds(where: isRed)
            #expect(!red.isNull && red.maxX <= visible.maxX + 1)
        }
        #expect(image(of: layout).bounds(where: isRed).maxX > visible.maxX + 10)
    }

    @Test("The colors fit to the appearance in which the code is drawn")
    func followsTheAppearance() {
        var layout = layout("let value")
        let tokens = [MarkdownSyntaxToken(NSRange(location: 0, length: 9), kind: .comment)]
        layout.setCodeColors(CodeColors(palette: SyntaxPalette(.standard), tokens: tokens), at: 0)
        func brightness(_ appearance: TestAppearance) -> UInt8 {
            let image = TestImage(size: layout.size, appearance: appearance) { context in
                layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: .test)
            }
            return stride(from: 0, to: image.pixels.count, by: 4)
                .filter { image.pixels[$0 + 3] > 240 }
                .map { image.pixels[$0 + 1] }.max() ?? 0
        }
        #expect(brightness(.light) < 120 && brightness(.dark) > 150)
    }
}

@MainActor
extension LayoutUnit {
    /// Draws the unit alone with a part in another color.
    fileprivate func draw(in context: CGContext, highlight: TextColorSpan) {
        content?.draw(
            in: context,
            dirtyRect: content?.drawingBounds ?? .zero,
            environment: DrawingEnvironment.test
                .relative(to: segment, codeColors: codeColors, highlightColors: [highlight]),
        )
    }
}
#endif
