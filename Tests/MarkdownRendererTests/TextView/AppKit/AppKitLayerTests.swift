#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import PDFKit
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct AppKitLayerTests {
    /// Draws all layers that need it, and returns how often every unit was drawn so far.
    private func draw(_ view: MarkdownTextView) -> [MarkdownSegment.ID: Int] {
        var counts: [MarkdownSegment.ID: Int] = [:]
        for (id, unit) in view.layers.units {
            unit.layer.displayIfNeeded()
            counts[id.unit, default: 0] += unit.drawingCount
        }
        return counts
    }

    @Test("Text that was measured without a limit gets a layer that is as wide as the text")
    func layersAreNotWiderThanTheText() {
        // The view asks for the ideal width first, and short lines keep that layout.
        let stage = TestStage("Short\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n- Item", font: .systemFont(ofSize: 13.5))
        #expect(stage.view.intrinsicContentSize.width < 100)
        stage.view.needsLayout = true
        stage.settle()
        #expect(stage.view.layers.units.count == 3)
        for layer in stage.view.layers.units.values.map(\.layer) {
            #expect(layer.bounds.width < 150)
            layer.displayIfNeeded()
            #expect(layer.contents != nil)
        }
    }

    @Test("Only units near the visible area have a layer, and scrolling uses the layers again")
    func onlyVisibleUnitsHaveALayer() async throws {
        let stage = TestStage(TestDocuments.long(paragraphs: 1000), size: CGSize(width: 320, height: 300))
        try await stage.settleCompletely()
        #expect(stage.view.frame.height > 20000)
        // The view would need hundreds of megabytes for pixels of its own.
        #expect(stage.view.layer?.contents == nil)
        var known: Set<ObjectIdentifier> = []
        for y in stride(from: 0, to: stage.view.frame.height - 300, by: 100) {
            stage.scroll(to: y)
            let layout = stage.view.controller.layout
            let visible = layout.unitIndices(in: CGRect(x: 0, y: y, width: 320, height: 300))
            let shown = Set(stage.view.layers.units.keys.map(\.unit))
            #expect(layout.units[visible].allSatisfy { $0.content?.drawingBounds.isEmpty != false || shown.contains($0.id) })
            #expect(shown.count < 80)
            known.formUnion(stage.view.layers.units.values.map { ObjectIdentifier($0) })
        }
        #expect(known.count < 150)
    }

    @Test("New text only draws the units it changes, and the others just move")
    func newTextOnlyDrawsWhatChanged() {
        let source = "Short\n\n- One\n- Two\n\nThe end"
        let stage = TestStage(source)
        let before = draw(stage.view)
        let positions = stage.view.layers.units.mapValues(\.layer.position)
        #expect(before.count == 4 && before.values.allSatisfy { $0 == 1 })

        stage.view.document = MarkdownDocument(parsing: source.replacing(
            "Short",
            with: "Not short anymore, because it is now a paragraph with several lines",
        ))
        stage.settle()
        let changed = stage.view.document.segments[0].id
        let after = draw(stage.view)
        #expect(after.allSatisfy { $0.value == ($0.key == changed ? 2 : 1) })
        for (id, unit) in stage.view.layers.units where id.unit != changed {
            #expect(unit.layer.position.y > positions[id]?.y ?? .infinity)
            #expect(unit.layer.animationKeys() == nil)
        }
    }

    @Test("Appearance, accent color and scale draw again without a new layout")
    func environmentChangesDrawAgain() {
        let stage = TestStage("Hello [link](https://example.com)\n\n- Item")
        stage.window.appearance = NSAppearance(named: .aqua)
        let units = stage.view.controller.layout.units.map { ObjectIdentifier($0.content ?? RuleUnitContent(theme: .default)) }
        let light = draw(stage.view)
        stage.window.appearance = NSAppearance(named: .darkAqua)
        stage.view.viewDidChangeEffectiveAppearance()
        let dark = draw(stage.view)
        #expect(dark.allSatisfy { $0.value == (light[$0.key] ?? 0) + 1 })
        NotificationCenter.default.post(name: NSColor.systemColorsDidChangeNotification, object: nil)
        #expect(draw(stage.view).allSatisfy { $0.value == (light[$0.key] ?? 0) + 2 })
        stage.view.tint = .systemRed
        #expect(draw(stage.view).allSatisfy { $0.value == (light[$0.key] ?? 0) + 3 })
        #expect(stage.view.controller.layout.units
            .map { ObjectIdentifier($0.content ?? RuleUnitContent(theme: .default)) } == units)
        // Nothing changed, so there is nothing to draw.
        stage.view.updateLayers()
        #expect(draw(stage.view).allSatisfy { $0.value == (light[$0.key] ?? 0) + 3 })
    }

    @Test("The layers cover everything the units draw")
    func theLayersCoverTheUnits() {
        let stage = TestStage(TestDocuments.scripts)
        for unit in stage.view.controller.layout.units {
            guard let content = unit.content,
                  let shown = stage.view.layers.units[UnitTile.ID(unit: unit.id, row: 0, column: 0)] else { continue }
            #expect(shown.layer.bounds == content.drawingBounds)
            #expect(shown.layer.position == CGPoint(
                x: unit.frame.minX + content.drawingBounds.minX,
                y: unit.frame.minY + content.drawingBounds.minY,
            ))
        }
    }

    @Test("Very high units are split into tiles, which are only drawn near the visible area")
    func highUnitsAreSplit() async throws {
        let stage = TestStage(String(repeating: "Many words in one paragraph. ", count: 4000))
        try await stage.settleCompletely()
        #expect(stage.view.controller.layout.units.count == 1 && stage.view.frame.height > 10000)
        for y in [0, 3000, stage.view.frame.height - 400] {
            stage.scroll(to: y)
            let layers = stage.view.layers.units.values.map(\.layer)
            #expect(layers.count <= 4 && layers.allSatisfy { $0.bounds.height <= UnitTile.maximumLength })
            let covered = layers.map(\.frame).reduce(CGRect.null) { $0.union($1) }
            #expect(covered.minY <= y && covered.maxY >= y + 400)
        }
    }

    @Test("Decorations have a layer without pixels, apart from markers")
    func decorationsHaveLayers() {
        let stage = TestStage("- One\n- Two\n\n> Quote\n\n```\ncode\n```\n\n---")
        let decorations = stage.view.layers.decorations
        for decoration in decorations {
            decoration.layer.displayIfNeeded()
        }
        let kinds = decorations.compactMap { $0.shape?.kind }
        #expect(kinds.count { if case .marker = $0 { true } else { false } } == 2)
        #expect(kinds.contains(.quoteBar) && kinds.contains(where: \.isCodeBackground) && kinds.contains(.thematicBreak))
        #expect(decorations.allSatisfy { decoration in
            if case .marker = decoration.shape?.kind { decoration.layer.contents != nil }
            else { decoration.layer.contents == nil }
        })
    }

    @Test("The header of every code block lies above its background, whatever the layers showed before")
    func headersLieAboveTheBackground() {
        struct RedHeaderStyle: MarkdownCodeBlockStyle {
            func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
                MarkdownCodeBlockAppearance(
                    background: .black,
                    header: MarkdownCodeBlockAppearance.Header(background: Color(red: 1, green: 0, blue: 0)),
                )
            }
        }
        let stage = TestStage("> Quote\n\n- One\n- Two\n\n---\n\n---", size: CGSize(width: 320, height: 800))
        stage.view.codeBlockStyle = RedHeaderStyle()
        for count in 1 ... 4 {
            stage.view
                .document = MarkdownDocument(parsing: Array(repeating: "```\na\n```", count: count).joined(separator: "\n\n"))
            let image = stage.image()
            let headers = stage.view.layers.decorations.filter {
                if case .codeHeader = $0.shape?.kind { true } else { false }
            }
            #expect(headers.count == count)
            for header in headers {
                let frame = header.layer.frame
                let offset = (Int(frame.midY * image.scale) * image.width + Int(100 * image.scale)) * 4
                #expect(image.pixels[offset] > 200 && image.pixels[offset + 1] < 80)
            }
        }
    }

    // MARK: Other contexts
    @Test("Printing draws the whole document as text")
    func printingDrawsTheWholeDocument() {
        let source = "First words\n\n" + TestDocuments.long(paragraphs: 800) + "\n\nLast words"
        let stage = TestStage(source, font: .systemFont(ofSize: 13.1))
        #expect(!stage.view.controller.layout.isComplete)
        let estimate = stage.view.frame.height
        var pages = NSRange()
        #expect(!stage.view.knowsPageRange(&pages))
        #expect(stage.view.controller.layout.isComplete && stage.view.frame.height != estimate)
        func text(y: CGFloat) -> String? {
            PDFDocument(data: stage.view.dataWithPDF(inside: CGRect(x: 0, y: y, width: 320, height: 200)))?.string
        }
        #expect(text(y: 0)?.contains("First words") == true)
        #expect(text(y: stage.view.frame.height - 200)?.contains("Last words") == true)
    }

    @Test("A view without a window can be drawn into an image")
    func aViewWithoutAWindowCanBeDrawn() throws {
        let view = MarkdownTextView(frame: CGRect(x: 0, y: 0, width: 300, height: 200))
        view.theme.text.color = .red
        view.document = MarkdownDocument(parsing: "Hello **world**\n\n- One\n- Two")
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let image = TestImage(size: view.bounds.size, scale: 1) { context in
            guard let image = bitmap.cgImage else { return }
            context.draw(image, in: view.bounds)
        }
        #expect(image.bounds { red, green, _, alpha in alpha > 100 && red > 150 && green < 100 }.height > 40)
    }
}
#endif
