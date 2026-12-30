#if Math && (os(iOS) || os(macOS) || os(visionOS))

/// Draws LaTeX formulas with [SwiftMath](https://github.com/mgriebling/SwiftMath).
///
/// It only exists with the package trait `Math`, which is off by default so that apps without formulas do not contain
/// SwiftMath and its fonts. Turn it on in `Package.swift`:
///
/// ```swift
/// .package(
///     url: "https://github.com/alexanderwe/swift-markdown-renderer",
///     .upToNextMinor(from: "0.1.0"),
///     traits: ["Math"]
/// )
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
/// Formulas can come from untrusted sources. The source is shown instead of a formula that SwiftMath does not support or
/// that is too long. Colors are ignored, because a formula always has the color of its text.
///
/// The trait has no effect on tvOS and watchOS, where SwiftMath is not available.
///
/// - Note: The renderer sets `MTLayoutConventions.current` of SwiftMath to `.tex`. This also changes the formulas of an app that
///   uses SwiftMath itself.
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
        /// Without serifs, so it matches the system font.
        case kpSans
        /// Without serifs, so it matches the system font.
        case firaSans
        /// Without serifs, so it matches the system font.
        case leteSans
        /// Without serifs, so it matches the system font.
        case notoSans
    }

    // MARK: - Public Properties
    public let font: Font

    // MARK: - Initializers
    public init(font: Font = .latinModern) {
        self.font = font
        FormulaTypesetter.prepareSoon(font)
    }

    // MARK: - Methods
    public func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage {
        try await FormulaQueue.shared.render(latex, font: font, configuration: configuration)
    }
}

extension SwiftMathRenderer: ImmediateMathRenderer {
    // MARK: - Private Properties
    /// The number of UTF-8 bytes. Longer formulas can take several milliseconds.
    private static let maximumImmediateLength = 200

    // MARK: - Methods
    func renderImmediately(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        // Brackets that grow with a tall box take much longer than anything else of this length.
        guard latex.utf8.count <= Self.maximumImmediateLength, !latex.contains(#"\rule"#) else {
            throw .renderingFailed(FormulaTypesetter.Busy())
        }
        return try FormulaTypesetter.renderIfReady(latex, font: font, configuration: configuration)
    }
}

/// Renders one formula after the other, so that many formulas do not block several threads.
private actor FormulaQueue {
    // MARK: - Public Properties
    static let shared = FormulaQueue()

    // MARK: - Methods
    func render(
        _ latex: String,
        font: SwiftMathRenderer.Font,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage {
        // It can have scrolled out of view while others were rendered.
        guard !Task.isCancelled else { throw .renderingFailed(CancellationError()) }
        return try FormulaTypesetter.render(latex, font: font, configuration: configuration)
    }
}
#endif
