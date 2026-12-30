public import CoreGraphics

/// Turns LaTeX formulas into images.
///
/// The renderer is called on a background thread. If it throws, the LaTeX source is shown instead.
///
/// Images are kept and shared by all views whose renderers are equal. Structures get the `Hashable` conformance for free if all
/// their properties are hashable. Classes and actors are compared by their identity.
public protocol MarkdownMathRenderer: Sendable, Hashable {
    /// Returns the image of a formula. Throwing an error shows the LaTeX source instead.
    func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage
}

extension MarkdownMathRenderer where Self: AnyObject {
    public static func == (lhs: Self, rhs: Self) -> Bool {
        lhs === rhs
    }

    public nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(ObjectIdentifier(self))
    }
}

/// A renderer that needs so little time that it can be called on the main thread.
///
/// The formulas of a message are then visible at once, instead of replacing their source a moment later.
protocol ImmediateMathRenderer: MarkdownMathRenderer {
    func renderImmediately(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) throws(MarkdownMathError) -> MarkdownMathImage
}

/// The reasons why a formula cannot be rendered.
///
/// Later versions can add other reasons, so a `switch` over them needs an `@unknown default`.
#if hasAttribute(nonexhaustive)
@nonexhaustive
#endif
public enum MarkdownMathError: Error {
    /// The LaTeX source is malformed or uses commands the renderer does not know. The renderer is not asked again.
    case invalidFormula(reason: String)
    /// The formula is valid, but no image could be created. A view does not try it again, but the next one does.
    case renderingFailed(any Error)
}

/// The place where a formula appears, and the size it needs there.
public struct MarkdownMathConfiguration: Sendable, Hashable {
    /// Whether a formula is part of a sentence or stands on its own.
    public enum Style: Sendable, Hashable {
        /// The formula is part of a line of text.
        case inline
        /// The formula stands on its own line.
        case display
    }

    // MARK: - Public Properties
    public let style: Style
    public let fontSize: CGFloat
    public let displayScale: CGFloat

    // MARK: - Initializers
    public init(style: Style, fontSize: CGFloat, displayScale: CGFloat) {
        self.style = style
        self.fontSize = fontSize
        self.displayScale = displayScale
    }
}

/// A formula whose opaque pixels are filled with the text color when it is drawn.
///
/// Changing the color or switching between light and dark therefore needs no new image.
public struct MarkdownMathImage: Sendable {
    // MARK: - Public Properties
    public let mask: CGImage

    /// The size in points.
    public let size: CGSize

    /// The distance from the baseline to the bottom of the image in points.
    public let descent: CGFloat

    // MARK: - Initializers
    public init(mask: CGImage, size: CGSize, descent: CGFloat) {
        self.mask = mask
        self.size = size
        self.descent = descent
    }
}
