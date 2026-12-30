#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct HighlightTests {
    @Observable
    final class Model {
        // MARK: - Public Properties
        var source: String
        var isComplete = true
        var highlights: [MarkdownHighlight] = []
        var animation: any MarkdownStreamingAnimation = .identity

        // MARK: - Initializers
        init(_ source: String) {
            self.source = source
        }
    }

    private struct Content: View {
        // MARK: - Public Properties
        let model: Model

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                MarkdownView(model.source, isComplete: model.isComplete)
                    .markdownHighlights(model.highlights)
                    .markdownStreamingAnimation(model.animation)
                    .font(.system(size: 17))
            }
        }
    }

    /// A line below the text.
    private struct Underline: Shape {
        func path(in rect: CGRect) -> Path {
            Path(CGRect(x: rect.minX, y: rect.maxY - 2, width: rect.width, height: 2))
        }
    }

    private struct Shown {
        let frame: CGRect
        let opacity: Float
        let color: CGColor?
    }

    /// Everything that is highlighted, in the coordinate system of the document.
    private func shapes(in view: MarkdownTextView) -> [Shown] {
        view.highlightLayers.layers.values.flatMap { unit in
            (unit.sublayers as? [CAShapeLayer] ?? []).flatMap { layer in
                (layer.path?.subpathFrames ?? []).map { part in
                    let origin = CGPoint(x: unit.position.x - unit.bounds.minX, y: unit.position.y - unit.bounds.minY)
                    let frame = part.offsetBy(dx: origin.x, dy: origin.y)
                    return Shown(frame: frame, opacity: layer.opacity, color: layer.fillColor)
                }
            }
        }.sorted { ($0.frame.minY, $0.frame.minX) < ($1.frame.minY, $1.frame.minX) }
    }

    /// Shows a document with a highlighted word.
    private func host(_ source: String, highlighting text: String) throws -> (HostedView<Content>, MarkdownTextView, NSRange) {
        let model = Model(source)
        let range = (MarkdownDocument(parsing: source).text as NSString).range(of: text)
        try #require(range.location != NSNotFound)
        model.highlights = [MarkdownHighlight(range)]
        let host = HostedView(Content(model: model))
        return try (host, #require(host.textView), range)
    }

    // MARK: Positions
    @Test("Every line gets a shape around its text", arguments: [
        ("One **needle** here", "needle", 1),
        ("- A list\n  - with a needle", "needle", 1),
        ("# Heading\n\nSome words " + String(repeating: "needle ", count: 30), String(repeating: "needle ", count: 30), 4),
        ("هذه فقرة طويلة باللغة العربية تحتوي على كلمة", "طويلة", 1),
        ("```swift\nlet one = 1\nlet two = 2\n```", "one = 1\nlet two", 2),
        ("| A | B |\n|---|---|\n| 1 | needle |", "needle", 1),
    ])
    func everyLineGetsAShape(source: String, text: String, minimumCount: Int) throws {
        let (_, view, range) = try host(source, highlighting: text.trimmingCharacters(in: .whitespaces))
        let lines = view.controller.layout.textRects(for: range).filter { $0.width > 0 }
        let shapes = shapes(in: view).map(\.frame)
        #expect(lines.count >= minimumCount && !shapes.isEmpty)
        for line in lines {
            let padded = line.insetBy(dx: -2.5, dy: -1.5)
            #expect(shapes.contains { $0.contains(line) }, "\(line) \(shapes)")
            #expect(shapes.contains { $0.intersects(line) && $0.minX >= padded.minX && $0.maxX <= padded.maxX })
        }
    }

    @Test("A highlight that covers several paragraphs continues in each of them")
    func aHighlightCoversSeveralParagraphs() throws {
        let (_, view, _) = try host("One two\n\nThree\n\nFour five", highlighting: "Three")
        view.highlights = [MarkdownHighlight(NSRange(location: 4, length: (view.document.text as NSString).length - 9))]
        let text = view.controller.layout.textRects(for: view.highlights[0].range)
        let shapes = shapes(in: view).map(\.frame)
        #expect(shapes.count == 3 && text.count == 3)
        #expect(zip(shapes, text).allSatisfy { $0.contains($1) })
    }

    @Test("Only the part that exists is highlighted")
    func onlyTheExistingPartIsHighlighted() throws {
        let model = Model("One two")
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        for range in [
            NSRange(location: NSNotFound, length: 0), NSRange(location: 100, length: 5), NSRange(location: 2, length: 0),
            NSRange(location: Int.max - 2, length: 10), NSRange(location: -5, length: 7), NSRange(location: 3, length: -2),
        ] {
            view.highlights = [MarkdownHighlight(range)]
            #expect(shapes(in: view).isEmpty, "\(range)")
        }
        view.highlights = [MarkdownHighlight(NSRange(location: 4, length: 1000))]
        let word = try #require(view.controller.layout.textRects(for: NSRange(location: 4, length: 3)).first)
        #expect(shapes(in: view).count == 1 && shapes(in: view)[0].frame.contains(word))
    }

    @Test("Highlights stay at their text while wide code scrolls")
    func highlightsFollowWideContent() throws {
        let line = "let text = \"" + String(repeating: "wide ", count: 40) + "needle\""
        let (_, view, range) = try host("Text\n\n```swift\n\(line)\n```", highlighting: "needle")
        let content = try #require(view.controller.layout.wideContent(ofUnitAt: 1))
        #expect(shapes(in: view)[0].frame.minX > 400)
        view.controller.scroll(content.id, to: content.maximumOffset)
        view.highlightsDidChange()
        let rect = try #require(view.controller.layout.textRects(for: range).first)
        #expect(shapes(in: view)[0].frame.contains(rect) && rect.maxX < 400)
        #expect(view.highlightLayers.layers.values.allSatisfy { $0.masksToBounds })
    }

    // MARK: Changes
    @Test("Highlights appear and disappear without a new layout and without animations")
    func highlightsDoNotChangeTheLayout() async throws {
        let model = Model("One needle\n\nTwo\n\nAnother needle")
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        let contents = view.controller.layout.units.compactMap { $0.content.map(ObjectIdentifier.init) }
        model.highlights = [MarkdownHighlight(NSRange(location: 4, length: 6))]
        await host.wait { !shapes(in: view).isEmpty }
        #expect(shapes(in: view).count == 1)

        model.highlights = [MarkdownHighlight(NSRange(location: 0, length: 3), appearance: .prominent)]
        let start = shapes(in: view)[0].frame
        await host.wait { shapes(in: view)[0].frame != start }
        #expect(shapes(in: view)[0].frame.minX < start.minX)
        for unit in view.highlightLayers.layers.values {
            #expect(([unit] + (unit.sublayers ?? [])).allSatisfy { ($0.animationKeys() ?? []).isEmpty })
        }

        model.highlights = []
        await host.wait { shapes(in: view).isEmpty }
        #expect(shapes(in: view).isEmpty && (view.highlightLayers.root.sublayers ?? []).isEmpty)
        #expect(view.controller.layout.units.compactMap { $0.content.map(ObjectIdentifier.init) } == contents)
    }

    @Test("The same highlights are not created again, also with a shape of the app")
    func theSameHighlightsAreNotCreatedAgain() throws {
        func highlights(_ shape: some Shape) -> [MarkdownHighlight] {
            let appearance = MarkdownHighlightAppearance(background: .green, textColor: .red, shape: shape)
            return [MarkdownHighlight(NSRange(location: 0, length: 3), appearance: appearance)]
        }
        let model = Model("One two")
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        view.highlights = highlights(Underline())
        let layer = try #require(view.highlightLayers.layers.values.first)
        #expect(layer.updateCount == 1 && shapes(in: view)[0].frame.height == 2)
        view.highlights = highlights(Underline())
        view.highlightsDidChange()
        #expect(layer.updateCount == 1)
        view.highlights = highlights(Capsule())
        #expect(layer.updateCount == 2 && shapes(in: view)[0].frame.height > 15)
    }

    @Test("Later highlights are above earlier ones, wherever they begin")
    func laterHighlightsAreAbove() throws {
        let model = Model("One two three")
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        // The named colors are different in dark mode.
        let red = MarkdownHighlight(
            NSRange(location: 4, length: 3),
            appearance: MarkdownHighlightAppearance(background: Color(red: 1, green: 0, blue: 0), textColor: .white),
        )
        let blue = MarkdownHighlight(
            NSRange(location: 0, length: 13),
            appearance: MarkdownHighlightAppearance(background: Color(red: 0, green: 0, blue: 1), textColor: .black),
        )
        for (highlights, last) in [([red, blue], blue), ([blue, red], red)] {
            view.highlights = highlights
            let layers = try #require(view.highlightLayers.layers.values.first?.sublayers as? [CAShapeLayer])
            #expect(layers.count == 2 && layers.last?.fillColor == PlatformColor(last.appearance.background).cgColor)
            let segment = view.document.segments[0]
            let colors = view.controller.highlightList.relative(to: segment).textColors
            #expect(colors.last?.color == last.appearance.textColor.map { PlatformColor($0) })
        }
    }

    @Test("Highlights remain while more text arrives, and appear together with their text")
    func highlightsFollowStreaming() async throws {
        let model = Model("The needle")
        model.isComplete = false
        model.highlights = [NSRange(location: 4, length: 6), NSRange(location: 20, length: 6)].map { MarkdownHighlight($0) }
        model.animation = .fade(duration: 0.5)
        let host = HostedView(Content(model: model))
        let view = try #require(host.textView)
        #expect(shapes(in: view).map(\.opacity) == [1])
        model.source += " and other needles"
        var opacities: Set<Float> = []
        await host.wait {
            // A window that is not on screen has no display link.
            view.highlightsDidChange()
            let shapes = shapes(in: view)
            guard shapes.count > 1 else { return false }
            #expect(shapes[0].opacity == 1)
            opacities.formUnion(shapes.dropFirst().map(\.opacity))
            return opacities.contains(1)
        }
        let first = try #require(opacities.min())
        #expect(first < 0.9 && opacities.contains(1), "\(opacities)")
        #expect(shapes(in: view).count == 2)
    }

    @Test("A highlight keeps its shape while the pieces of its text appear", arguments: [
        ("Some highlighted words here", "highlighted words"),
        ("Some `highlighted words` here", "highlighted words"),
        ("| A |\n|---|\n| highlighted words |", "highlighted words"),
        ("كلمات highlighted نص عربي هنا", "highlighted نص عربي"),
    ])
    func shapeWhileAppearing(source: String, text: String) throws {
        let (_, view, range) = try host(source, highlighting: text)
        let highlights = HighlightList([
            MarkdownHighlight(range, appearance: MarkdownHighlightAppearance(background: .green, shape: .capsule)),
        ])
        let pieces = [0 ..< 4, 4 ..< 9, 9 ..< range.length].enumerated().map { index, piece in
            Reveal(
                range: range.location + piece.lowerBound ..< range.location + piece.upperBound,
                appearance: MarkdownStreamingAppearance(opacity: 0.8 - 0.2 * Double(index)),
            )
        }
        func paths(reveals: [Reveal]) throws -> [(path: CGPath, opacity: Float)] {
            let layers = HighlightLayers()
            layers.show(highlights, in: view.controller.layout, area: .infinite, reveals: reveals, displayScale: 2)
            let unit = try #require(layers.layers.values.first)
            return try (unit.sublayers as? [CAShapeLayer] ?? []).map { try (#require($0.path), $0.opacity) }
        }
        let whole = try #require(paths(reveals: []).first).path
        let parts = try paths(reveals: pieces)
        #expect(Set(parts.map(\.opacity)) == [0.8, 0.6, 0.4])
        // Between the pixels, where neither the parts nor the shape have an edge.
        let bounds = whole.boundingBoxOfPath.insetBy(dx: -4, dy: -4)
        for x in stride(from: bounds.minX.rounded() + 0.25, to: bounds.maxX, by: 0.5) {
            for y in stride(from: bounds.minY + 0.3, to: bounds.maxY, by: 1.3) {
                let point = CGPoint(x: x, y: y)
                let count = parts.count { $0.path.contains(point) }
                try #require(count == (whole.contains(point) ? 1 : 0), "\(count) parts at \(point)")
            }
        }
    }

    @Test("The standard highlight has another color in dark mode, the prominent one does not")
    func highlightsAdaptToTheAppearance() {
        func color(_ color: Color, _ appearance: TestAppearance) -> CGColor? {
            var result: CGColor?
            appearance.perform { result = PlatformColor(color).cgColor }
            return result
        }
        let (automatic, prominent) = (MarkdownHighlightAppearance.automatic, MarkdownHighlightAppearance.prominent)
        #expect(color(automatic.background, .light) != color(automatic.background, .dark))
        #expect(color(prominent.background, .light) == color(prominent.background, .dark))
        #expect(automatic.textColor == nil && prominent.textColor == .black)
    }

    // MARK: Colors of the text
    @Test("The color of the text replaces all others and disappears again", arguments: [
        "Some needle here", "A [link with a needle](https://example.com)", "The `needle` in code",
        "| A | B |\n|---|---|\n| 1 | the needle |", "```\nlet needle = 1\n```", "> a needle in a quote",
    ])
    func theColorOfTheTextIsReplaced(source: String) throws {
        let request = LayoutRequest(source)
        let layout = LayoutEngine.isolated().finishedLayout(request)
        let unit = try #require(layout.units.first { $0.segment.textRange.length > 0 && $0.content != nil })
        let range = (request.document.text as NSString).range(of: "needle")
        let isRed = { (red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8) in
            alpha > 150 && red > 150 && green < 60 && blue < 60
        }
        let content = try #require(unit.content)
        func image(_ highlights: [MarkdownHighlight]) -> TestImage {
            let colors = HighlightList(highlights).relative(to: unit.segment).textColors
            return TestImage(size: content.size) { context in
                content.draw(
                    in: context,
                    dirtyRect: CGRect(origin: .zero, size: content.size),
                    environment: DrawingEnvironment.test.relative(
                        to: unit.segment,
                        codeColors: unit.codeColors,
                        highlightColors: colors,
                    ),
                )
            }
        }
        let before = image([])
        #expect(before.bounds(where: isRed).isNull)
        let red = MarkdownHighlightAppearance(background: .yellow, textColor: Color(red: 1, green: 0, blue: 0))
        let highlighted = image([MarkdownHighlight(range, appearance: red)]).bounds(where: isRed)
        let relative = NSRange(location: range.location - unit.segment.textRange.location, length: range.length)
        let expected = try #require(content.textRects(for: relative).first)
        #expect(expected.insetBy(dx: -1, dy: -1).contains(highlighted) && highlighted.width > expected.width * 0.8)
        #expect(image([]).pixels == before.pixels)
    }

    @Test("Setting the same colors again does not draw the text again")
    func theSameColorsAreEqual() {
        for color in [Color.red, .black, .primary, .accentColor, Color(red: 0.2, green: 0.4, blue: 0.6), .blue.opacity(0.5)] {
            #expect(PlatformColor(color) == PlatformColor(color), "\(color)")
        }
    }

    // MARK: Order and environment
    @Test("The selection is above the highlights, and the text above both")
    func theSelectionIsAbove() throws {
        let (_, view, _) = try host("One needle", highlighting: "needle")
        let layers = try #require(view.highlightLayers.root.superlayer?.sublayers)
        let index = try #require(layers.firstIndex { $0 === view.highlightLayers.root })
        let selection = try #require(layers.firstIndex { $0 === view.selectionHighlightLayer })
        #expect(index < selection && selection < layers.count - 1)
    }

    @Test("A Markdown view in the view of a block does not inherit ranges of the text around it")
    func nestedViewsDoNotInheritRanges() throws {
        var selection: NSRange? = NSRange(location: 0, length: 1)
        var scrollTarget: NSRange? = NSRange(location: 0, length: 1)
        let view = MarkdownView("Text\n\n```a\n1\n```")
            .markdownBlockView(for: .codeBlock) { MarkdownView($0.source) }
            .markdownHighlights([MarkdownHighlight(NSRange(location: 0, length: 1))])
            .markdownSelection(Binding { selection } set: { selection = $0 })
            .markdownScrollTarget(Binding { scrollTarget } set: { scrollTarget = $0 })
        let host = HostedView(view)
        let outer = try #require(host.textView)
        func texts(in view: PlatformView) -> [MarkdownTextView] {
            (view as? MarkdownTextView).map { [$0] } ?? view.subviews.flatMap(texts)
        }
        let nested = try #require(outer.customBlockViews.flatMap(texts).first)
        #expect(outer.highlights.count == 1 && outer.selectedRange?.length == 1)
        #expect(nested.highlights.isEmpty && nested.selectedRange == nil && nested.scrollRequest == nil)
    }
}

extension CGPath {
    /// The frames of all parts that begin with a new point, even if they touch each other.
    fileprivate var subpathFrames: [CGRect] {
        var paths: [CGMutablePath] = []
        applyWithBlock { pointer in
            let element = pointer.pointee
            switch element.type {
            case .moveToPoint:
                let path = CGMutablePath()
                path.move(to: element.points[0])
                paths.append(path)
            case .addLineToPoint: paths.last?.addLine(to: element.points[0])
            case .addQuadCurveToPoint: paths.last?.addQuadCurve(to: element.points[1], control: element.points[0])
            case .addCurveToPoint:
                paths.last?.addCurve(to: element.points[2], control1: element.points[0], control2: element.points[1])
            default: break
            }
        }
        return paths.map(\.boundingBoxOfPath)
    }
}

extension MarkdownTextView {
    fileprivate var highlightLayers: HighlightLayers {
        #if canImport(UIKit)
        renderer.textHighlights
        #else
        layers.highlights
        #endif
    }

    fileprivate var selectionHighlightLayer: CALayer {
        #if canImport(UIKit)
        renderer.highlights
        #else
        layers.selectionLayer
        #endif
    }
}
#endif
