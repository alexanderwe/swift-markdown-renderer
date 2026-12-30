import SwiftUI

/// Everything apart from the content and the width that influences a layout.
///
/// A style is a snapshot of the view environment, so layouts can be created on any thread. It is part of the cache key.
struct RenderStyle: Sendable, Hashable {
    // MARK: - Public Properties
    var theme = MarkdownTheme.default
    var bodyFont: ResolvedFont

    /// Resolves the fonts of table styles with the same Dynamic Type size as the body font.
    ///
    /// Not part of the identity of a style, because equal contexts return different hash values.
    /// ``referenceFont`` represents it instead.
    let fontContext: Font.Context

    var lineSpacing: CGFloat = 0
    var alignment = TextAlignment.leading
    var layoutDirection = LayoutDirection.leftToRight
    /// Whether links are underlined if the theme does not decide it, see ``AccessibilityPreferences``.
    var underlinesLinks = AccessibilityPreferences().underlinesLinks
    var tableLayout = MarkdownTableLayout.scrolls
    var tableStyle: any MarkdownTableStyle = AutomaticMarkdownTableStyle()
    var codeBlockStyle: any MarkdownCodeBlockStyle = AutomaticMarkdownCodeBlockStyle()

    // MARK: - Private Properties
    /// The standard body font, which reflects all settings of ``fontContext``.
    private let referenceFont: ResolvedFont

    // MARK: - Initializers
    init(font: Font? = nil, fontContext: Font.Context) {
        self.fontContext = fontContext
        self.referenceFont = ResolvedFont(ctFont: Font.body.resolve(in: fontContext).ctFont)
        self.bodyFont = ResolvedFont(ctFont: (font ?? .body).resolve(in: fontContext).ctFont)
    }

    /// Creates a style without a SwiftUI environment, as needed by UIKit and AppKit.
    init(font: Font? = nil, dynamicTypeSize: DynamicTypeSize = .large) {
        var environment = EnvironmentValues()
        environment.dynamicTypeSize = dynamicTypeSize
        self.init(font: font, fontContext: environment.fontResolutionContext)
    }

    // MARK: - Methods
    func resolve(_ font: Font) -> ResolvedFont {
        ResolvedFont(ctFont: font.resolve(in: fontContext).ctFont)
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.theme == rhs.theme
            && lhs.bodyFont == rhs.bodyFont
            && lhs.referenceFont == rhs.referenceFont
            && lhs.lineSpacing == rhs.lineSpacing
            && lhs.alignment == rhs.alignment
            && lhs.layoutDirection == rhs.layoutDirection
            && lhs.underlinesLinks == rhs.underlinesLinks
            && lhs.tableLayout == rhs.tableLayout
            && AnyHashable(lhs.tableStyle) == AnyHashable(rhs.tableStyle)
            && AnyHashable(lhs.codeBlockStyle) == AnyHashable(rhs.codeBlockStyle)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(theme)
        hasher.combine(bodyFont)
        hasher.combine(referenceFont)
        hasher.combine(lineSpacing)
        hasher.combine(alignment)
        hasher.combine(layoutDirection)
        hasher.combine(underlinesLinks)
        hasher.combine(tableLayout)
        hasher.combine(AnyHashable(tableStyle))
        hasher.combine(AnyHashable(codeBlockStyle))
    }
}
