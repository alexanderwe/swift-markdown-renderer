public import CoreGraphics

/// Turns LaTeX formulas into images.
///
/// The renderer is called on a background thread. If it throws, the LaTeX source is shown instead.
public protocol MarkdownMathRenderer: Sendable {
    func render(
        _ latex: String,
        configuration: MarkdownMathConfiguration,
    ) async throws(MarkdownMathError) -> MarkdownMathImage
}

/// The reasons why a formula cannot be rendered.
public enum MarkdownMathError: Error {
    /// The LaTeX source is malformed or uses commands the renderer does not know.
    case invalidFormula(reason: String)
    /// The formula is valid, but no image could be created.
    case renderingFailed(any Error)
}

public struct MarkdownMathConfiguration: Sendable, Hashable {
    public enum Style: Sendable, Hashable {
        /// The formula is part of a line of text.
        case inline
        /// The formula stands on its own line.
        case display
    }

    public let style: Style
    public let fontSize: CGFloat
    public let displayScale: CGFloat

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
    public let mask: CGImage

    /// The size in points.
    public let size: CGSize

    /// The distance from the baseline to the bottom of the image in points.
    public let descent: CGFloat

    public init(mask: CGImage, size: CGSize, descent: CGFloat) {
        self.mask = mask
        self.size = size
        self.descent = descent
    }
}
