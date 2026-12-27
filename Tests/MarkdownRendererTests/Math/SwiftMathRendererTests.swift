#if Math && (os(iOS) || os(macOS) || os(visionOS))
import CoreGraphics
import Foundation
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
struct SwiftMathRendererTests {
    @Test("Renders a formula as a mask in the resolution of the screen", arguments: [1, 2, 3] as [CGFloat])
    func rendersAFormulaAsAMask(scale: CGFloat) async throws {
        let image = try await SwiftMathRenderer().render("x^2", configuration: .test(scale: scale))
        #expect(image.mask.isMask)
        #expect(image.mask.bitsPerPixel == 8)
        #expect(image.size.width * scale == CGFloat(image.mask.width))
        #expect(image.size.height * scale == CGFloat(image.mask.height))
        #expect((10 ... 20).contains(image.size.width))
        #expect((10 ... 16).contains(image.size.height))
        #expect(abs(image.descent) < 1)
    }
}

extension MarkdownMathConfiguration {
    static func test(_ style: Style = .inline, fontSize: CGFloat = 17, scale: CGFloat = 2) -> Self {
        MarkdownMathConfiguration(style: style, fontSize: fontSize, displayScale: scale)
    }
}
#endif
