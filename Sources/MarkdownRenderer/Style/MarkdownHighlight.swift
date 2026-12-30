public import Foundation
public import SwiftUI

/// A part of the text with a background, such as the match of a search or a quote.
///
/// Highlights do not change the layout, and the text stays selectable. If you do not choose an appearance, they look like the
/// matches of a search:
///
/// ```swift
/// MarkdownView(document)
///     .markdownHighlights(matches.map { MarkdownHighlight($0) })
/// ```
///
/// Assistive technologies do not announce highlights. Offer another way to get to them, for example a button for the next match
/// that uses ``SwiftUICore/View/markdownScrollTarget(_:)``.
///
/// Blocks that are replaced by a view of your app do not show highlights.
public struct MarkdownHighlight: Sendable {
    // MARK: - Public Properties
    /// The highlighted part of ``MarkdownRendererCore/MarkdownDocument/text``, in UTF-16 code units.
    ///
    /// Only the part that exists is highlighted, so a range can also point to text that has not arrived yet.
    public var range: NSRange
    public var appearance: MarkdownHighlightAppearance

    // MARK: - Initializers
    public init(_ range: NSRange, appearance: MarkdownHighlightAppearance = .automatic) {
        self.range = range
        self.appearance = appearance
    }
}

/// How a ``MarkdownHighlight`` looks.
///
/// Every line of the text gets its own shape. You can use any SwiftUI `Shape`, even in UIKit and AppKit:
///
/// ```swift
/// MarkdownHighlightAppearance(background: .green.opacity(0.3), shape: .capsule)
/// ```
public struct MarkdownHighlightAppearance: Sendable {
    // MARK: - Public Properties
    /// A yellow marker that keeps the colors of the text.
    public static let automatic = MarkdownHighlightAppearance(background: .yellow.opacity(0.35))

    /// Black text on yellow, whatever the appearance of the device is. It stands out between others with the automatic
    /// appearance, for example as the current match of a search.
    public static let prominent = MarkdownHighlightAppearance(
        background: Color(red: 1, green: 0.8, blue: 0),
        textColor: .black,
    )

    /// The color of the shape behind the text.
    public var background: Color

    /// The color of the text, or `nil` to keep its colors.
    public var textColor: Color?

    /// The shape behind every line. It gets the area of the text and a little space around it.
    public var shape: AnyShape

    // MARK: - Initializers
    public init(background: Color, textColor: Color? = nil, shape: some Shape = .rect(cornerRadius: 3)) {
        self.background = background
        self.textColor = textColor
        self.shape = AnyShape(shape)
    }
}
