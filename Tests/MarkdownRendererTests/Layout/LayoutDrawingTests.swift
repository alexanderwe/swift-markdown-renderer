#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct LayoutDrawingTests {
    @Test("Light and dark drawings differ without a new layout")
    func lightAndDarkDrawingsDifferWithoutANewLayout() {
        let engine = LayoutEngine.isolated()
        let layout = engine.finishedLayout(LayoutRequest("Text with `code`\n\n> Quote\n\n- [x] Item\n\n---\n\n```\ncode\n```"))
        let layouts = engine.cache.statistics.layouts
        let light = image(of: layout, appearance: .light)
        let dark = image(of: layout, appearance: .dark)
        #expect(engine.cache.statistics.layouts == layouts)
        #expect(image(of: layout, appearance: .light).pixels == light.pixels)

        // The same pixels are covered, and the text is dark in one image and bright in the other.
        // Soft edges can be a pixel wider in one of them.
        // Backgrounds count too, although they are much fainter in the light appearance.
        let lightBounds = light.bounds { _, _, _, alpha in alpha > 10 }
        let darkBounds = dark.bounds { _, _, _, alpha in alpha > 10 }
        #expect(lightBounds.width > 350)
        #expect(lightBounds.insetBy(dx: -0.5, dy: -0.5).contains(darkBounds))
        #expect(darkBounds.insetBy(dx: -0.5, dy: -0.5).contains(lightBounds))
        let isBlack = { (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) in alpha > 200 && max(red, green, blue) < 40 }
        let isWhite = { (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) in alpha > 200 && min(red, green, blue) > 190 }
        #expect(!light.bounds(where: isBlack).isNull && light.bounds(where: isWhite).isNull)
        #expect(!dark.bounds(where: isWhite).isNull && dark.bounds(where: isBlack).isNull)
    }

    @Test("Links are drawn with the current tint")
    func linksAreDrawnWithTheCurrentTint() throws {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("Go [here](https://example.com) now"))
        let content = try #require(layout.units.first?.content)
        let link = try #require(content.links().first)
        let linkRect = try #require(content.textRects(for: link.range).first)
        for (tint, channel) in [(PlatformColor.red, 0), (.blue, 2), (.red, 0)] {
            let drawing = image(of: layout, tint: tint)
            let colored = drawing.bounds { red, green, blue, alpha in
                alpha > 200 && [red, green, blue][channel] > 200 && green < 60
            }
            #expect(!colored.isNull)
            #expect(linkRect.insetBy(dx: -1, dy: -1).contains(colored))
        }
    }

    @Test("Links are underlined in their color if the theme or the user wants that", arguments: [
        (.automatic, false, false), (.automatic, true, true), (.always, false, true), (.never, true, false),
    ] as [(MarkdownTheme.LinkUnderline, Bool, Bool)])
    func underlinesLinks(theme: MarkdownTheme.LinkUnderline, user: Bool, expected: Bool) throws {
        var style = RenderStyle(font: .system(size: 17))
        style.theme.text.linkUnderline = theme
        style.underlinesLinks = user
        // Letters without parts below the baseline.
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("xx [xxxx](https://example.com) xx", style: style))
        let content = try #require(layout.units.first?.content)
        let link = try #require(content.links().first)
        let rect = try #require(content.textRects(for: link.range).first)
        let drawing = image(of: layout, tint: .red)
        let isRed = { (red: UInt8, green: UInt8, _: UInt8, alpha: UInt8) in alpha > 120 && red > 120 && green < 100 }
        #expect((drawing.bounds(where: isRed).maxY > content.firstBaseline + 1) == expected)
        #expect(rect.insetBy(dx: -1, dy: 0).contains(drawing.bounds(where: isRed)))
        // The text around the link has no line.
        let isBlack = { (red: UInt8, _: UInt8, _: UInt8, alpha: UInt8) in alpha > 120 && red < 100 }
        #expect(drawing.bounds(where: isBlack).maxY <= content.firstBaseline + 1)
    }

    @Test("A theme color for links wins over the tint")
    func aThemeColorForLinksWinsOverTheTint() {
        var style = RenderStyle()
        style.theme.text.linkColor = .red
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest("[here](https://example.com)", style: style))
        #expect(image(of: layout, tint: .blue).bounds { $3 > 200 && $2 > 200 && $0 < 60 }.isNull)
    }

    @Test("Drawing in tiles gives the same image as drawing at once", arguments: TestDocuments.all)
    func drawingInTilesGivesTheSameImageAsDrawingAtOnce(source: String) {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source))
        let size = CGSize(width: layout.width, height: layout.size.height)
        let whole = image(of: layout)
        let tiled = TestImage(size: size) { context in
            for y in stride(from: 0, to: size.height, by: 50) {
                context.saveGState()
                let tile = CGRect(x: 0, y: y, width: size.width, height: 50)
                context.clip(to: tile)
                layout.draw(in: context, dirtyRect: tile, environment: .test)
                context.restoreGState()
            }
        }
        #expect(whole.pixels == tiled.pixels)
    }

    @Test("Nothing is drawn outside of the drawing bounds", arguments: TestDocuments.all)
    func nothingIsDrawnOutsideOfTheDrawingBounds(source: String) {
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 200))
        let margin: CGFloat = 40
        for unit in layout.units {
            guard let content = unit.content else { continue }
            let bounds = content.drawingBounds
            let image = TestImage(size: CGSize(width: bounds.width + 2 * margin, height: bounds.height + 2 * margin)) { context in
                context.translateBy(x: margin - bounds.minX, y: margin - bounds.minY)
                content.draw(in: context, dirtyRect: bounds, environment: .test)
            }
            let ink = image.bounds { $3 > 0 }
            #expect(ink.isNull || CGRect(origin: CGPoint(x: margin, y: margin), size: bounds.size).contains(ink))
        }
    }

    @Test("The background of inline code surrounds the text evenly", arguments: [
        "Some `code` here", "(`code`)", "`code`", "Text `code`", "Some `c` here", "Text\\\n`code` here",
        "نص `code` هنا", "`code` هنا", "نص `code`", "نص text `code` text هنا",
    ])
    func theBackgroundOfInlineCodeSurroundsTheTextEvenly(source: String) throws {
        var style = RenderStyle(font: .system(size: 17))
        style.theme.text.color = .clear
        style.theme.inlineCode.color = Color(red: 1, green: 0, blue: 0)
        style.theme.inlineCode.background = Color(red: 0, green: 0, blue: 1)
        let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(source, width: 200, style: style))
        let unit = try #require(layout.units.first)
        let image = TestImage(size: CGSize(width: 240, height: 80)) { context in
            context.translateBy(x: 20, y: 20)
            unit.content?.draw(in: context, dirtyRect: CGRect(x: -20, y: -20, width: 240, height: 80), environment: .test)
        }
        let background = image.bounds { $3 > 200 && ($2 > 200 || $0 > 200) }
        let glyphs = image.bounds { $3 > 200 && $0 > 200 }
        let left = glyphs.minX - background.minX
        let right = background.maxX - glyphs.maxX
        #expect(left >= 3 && right >= 3, "\(left) \(right)")
        #expect(abs(left - right) <= 1.5, "\(left) \(right)")
    }
}

extension LayoutDrawingTests {
    private func image(
        of layout: DocumentLayout,
        appearance: TestAppearance = .light,
        tint: PlatformColor = .systemBlue,
    ) -> TestImage {
        let size = CGSize(width: layout.width, height: layout.size.height)
        return TestImage(size: size, appearance: appearance) { context in
            layout.draw(
                in: context,
                dirtyRect: CGRect(origin: .zero, size: size),
                environment: DrawingEnvironment(tint: tint, displayScale: 2),
            )
        }
    }
}
#endif
