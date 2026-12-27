#if Math && (os(iOS) || os(macOS) || os(visionOS))

/// Draws LaTeX formulas with [SwiftMath](https://github.com/mgriebling/SwiftMath).
///
/// It only exists with the package trait `Math`, which is off by default so that apps without formulas do not contain
/// SwiftMath and its fonts. Turn it on in `Package.swift`:
///
/// ```swift
/// .package(url: "https://github.com/…/swift-markdown-renderer.git", from: "1.0.0", traits: ["Math"])
/// ```
///
/// In Xcode, select the project, then the tab *Package Dependencies*, and turn on `Math` in the column *Traits*.
///
/// Every view then uses this renderer with its default font. Assign another one to change the font:
///
/// ```swift
/// textView.mathRenderer = SwiftMathRenderer(font: .firaSans)
/// ```
///
/// Formulas can come from untrusted sources. The source is shown instead of a formula that SwiftMath does not support, that
/// is nested too deeply or that is too long. Colors are ignored, because a formula always has the color of its text.
///
/// The trait has no effect on tvOS and watchOS, where SwiftMath is not available.
public struct SwiftMathRenderer: MarkdownMathRenderer {
    /// The fonts that come with SwiftMath. A usual text font has no symbols that grow with their content.
    public enum Font: Sendable, Hashable, CaseIterable {
        /// The font of LaTeX documents.
        case latinModern
        /// Similar to Times, with many symbols.
        case xits
        /// Similar to Times.
        case termes
        /// Similar to Palatino.
        case asana
        /// Similar to Garamond.
        case garamond
        case libertinus
        /// Upright letters that look like handwriting.
        case euler
        /// A light serif font.
        case kpLight
        /// The fonts without serifs match the system font best.
        case kpSans
        case firaSans
        case leteSans
        case notoSans
    }

    public let font: Font

    public init(font: Font = .latinModern) {
        self.font = font
        FormulaTypesetter.prepareSoon(font)
    }

    public func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage {
        let source = try FormulaSource(latex, limits: .background)
        return try await FormulaQueue.shared.render(source, font: font, configuration: configuration)
    }
}

extension SwiftMathRenderer: ImmediateMathRenderer {
    func renderImmediately(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        let source = try FormulaSource(latex, limits: .background)
        guard source.isWithin(.immediate) else { throw .renderingFailed(FormulaTypesetter.Busy()) }
        return try FormulaTypesetter.renderIfReady(source, font: font, configuration: configuration)
    }
}

/// Renders one formula after the other, so that many formulas do not block several threads.
private actor FormulaQueue {
    static let shared = FormulaQueue()

    func render(
        _ source: FormulaSource,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        // It can have scrolled out of view while others were rendered.
        guard !Task.isCancelled else { throw .renderingFailed(CancellationError()) }
        return try FormulaTypesetter.render(source, font: font, configuration: configuration)
    }
}
#endif
