#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Foundation
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
struct SwiftMathRendererTests {
    // MARK: - Private Properties
    private let renderer = SwiftMathRenderer()

    // MARK: - Methods

    // MARK: Quality
    @Test("Renders a formula as a mask in the resolution of the screen", arguments: [1, 2, 3] as [CGFloat])
    func rendersAFormulaAsAMask(scale: CGFloat) async throws {
        let image = try await renderer.render("x^2", configuration: .test(scale: scale))
        #expect(image.mask.isMask)
        #expect(image.mask.bitsPerPixel == 8)
        #expect(image.size.width * scale == CGFloat(image.mask.width))
        #expect(image.size.height * scale == CGFloat(image.mask.height))
        #expect((10 ... 20).contains(image.size.width))
        #expect((10 ... 16).contains(image.size.height))
        #expect(abs(image.descent) <= 1 / scale)
    }

    @Test(
        "The baseline is where the text around the formula has it",
        arguments: [MarkdownMathConfiguration.Style.inline, .display],
    )
    func hasTheRightBaseline(style: MarkdownMathConfiguration.Style) async throws {
        func descent(of latex: String) async throws -> CGFloat {
            try await renderer.render(latex, configuration: .test(style, fontSize: 100)).descent
        }
        // Round letters are slightly lower than the baseline.
        #expect(try await (0 ... 2).contains(descent(of: "x")))
        // Without a height, SwiftMath positions a formula in another way.
        #expect(try await (-30 ... -15).contains(descent(of: "-")))
        #expect(try await (18 ... 24).contains(descent(of: "y")))
        #expect(try await (24 ... 26).contains(descent(of: "(x)")))
    }

    @Test("Limits are above and below an operator in a display formula, and beside it in a line of text")
    func positionsLimits() async throws {
        let latex = #"\sum_{i=1}^n x"#
        let display = try await renderer.render(latex, configuration: .test(.display))
        let inline = try await renderer.render(latex, configuration: .test(.inline))
        #expect(display.size.height > 40)
        #expect(inline.size.height < 24)
    }

    @Test(
        "Nothing is cut off at the left and right edge",
        arguments: ["f", "j", #"\hat{f}"#, #"\int"#, #"\sqrt[n]{x}"#, #"\vec{F}"#, #"\Huge f"#],
    )
    func cutsNothingOff(latex: String) async throws {
        let mask = try await renderer.render(latex, configuration: .test(scale: 3)).mask
        let opacity = try #require(mask.dataProvider?.data as Data?)
        func isEmpty(column: Int) -> Bool {
            stride(from: column, to: opacity.count, by: mask.bytesPerRow).allSatisfy { opacity[$0] == 0 }
        }
        #expect(isEmpty(column: 0) && isEmpty(column: mask.width - 1))
        #expect(!isEmpty(column: mask.width / 2))
    }

    @Test("Every font has the symbols of a simple formula", arguments: SwiftMathRenderer.Font.allCases)
    func offersFonts(font: SwiftMathRenderer.Font) async throws {
        let image = try await SwiftMathRenderer(font: font).render(
            #"\int_0^1 \frac{\sqrt{x}}{\alpha}\,dx"#,
            configuration: .test(.display),
        )
        #expect((30 ... 60).contains(image.size.height))
    }

    // MARK: Mistakes
    @Test("Reports invalid and incomplete formulas", arguments: [
        "", " ", "\n", "{}", #"\frac{1"#, #"\frac{1}{"#, #"\left("#, #"\begin{aligned} a"#, #"\begin{array}{c"#, #"\end{matrix}"#,
        #"\text{a"#, #"\ce{H2"#, "}", #"\unknown{x}"#, #"\raisebox{1em}{x}"#, #"\rule{1000em}{1em}"#, #"\"#,
        String(repeating: "x", count: 4001), String(repeating: #"\sqrt{"#, count: 25) + "x" + String(repeating: "}", count: 25),
    ])
    func reportsInvalidFormulas(latex: String) async {
        do {
            _ = try await renderer.render(latex, configuration: .test())
            Issue.record("Expected an error")
        } catch {
            guard case .invalidFormula = error else {
                Issue.record("Unexpected error: \(error)")
                return
            }
        }
    }

    // MARK: Threads
    @Test("Short formulas are rendered immediately as soon as the font is loaded")
    func rendersShortFormulasImmediately() async throws {
        let expected = try await renderer.render("x^2", configuration: .test())
        // Other tests can use SwiftMath at the moment.
        while true {
            do {
                let image = try renderer.renderImmediately("x^2", configuration: .test())
                #expect(image.size == expected.size)
                #expect(image.descent == expected.descent)
                break
            } catch {
                guard case .renderingFailed = error else { throw error }
                try await Task.sleep(for: .milliseconds(1))
            }
        }
        // Can take too long for the main thread. This error leads to another attempt in the background.
        #expect {
            try renderer.renderImmediately(String(repeating: "x", count: 400), configuration: .test())
        } throws: { error in
            if case MarkdownMathError.renderingFailed = error { true } else { false }
        }
    }

    @Test("The main thread and background threads can render at the same time")
    func rendersOnSeveralThreads() async throws {
        let renderer = renderer
        let formulas = (0 ..< 200).map { #"\frac{\sqrt{x_{\#($0)}}}{\#($0)} + \sum_{i=1}^{\#($0)}"# }
        let sizes = await withTaskGroup(of: (Int, CGSize?).self) { group in
            for (index, formula) in formulas.enumerated() {
                group.addTask { await (index, try? renderer.render(formula, configuration: .test()).size) }
                if index.isMultiple(of: 5) {
                    await MainActor.run { _ = try? renderer.renderImmediately(formula, configuration: .test()) }
                }
            }
            return await group.reduce(into: [Int: CGSize]()) { $0[$1.0] = $1.1 }
        }
        for (index, formula) in formulas.enumerated() {
            #expect(try await renderer.render(formula, configuration: .test()).size == sizes[index])
        }
    }
}

extension MarkdownMathConfiguration {
    static func test(_ style: Style = .inline, fontSize: CGFloat = 17, scale: CGFloat = 2) -> Self {
        MarkdownMathConfiguration(style: style, fontSize: fontSize, displayScale: scale)
    }
}
#endif
