public import SwiftUI

/// A line around a table or a code block, or between their parts.
public struct MarkdownStroke: Sendable, Hashable {
    // MARK: - Public Properties
    /// A thin line that adapts to light and dark appearances.
    public static let separator = MarkdownStroke(color: Color.secondary.opacity(0.35))

    public var color: Color
    public var width: CGFloat

    // MARK: - Initializers
    public init(color: Color, width: CGFloat = 1) {
        self.color = color
        self.width = width
    }
}
