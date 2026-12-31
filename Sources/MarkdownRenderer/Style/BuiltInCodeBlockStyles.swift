import SwiftUI

/// The default style: the colors and distances of the theme, with the language and a button for copying above the code.
public struct AutomaticMarkdownCodeBlockStyle: MarkdownCodeBlockStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        var appearance = MarkdownCodeBlockAppearance(theme: configuration.theme)
        appearance.header = MarkdownCodeBlockAppearance.Header(color: configuration.theme.text.secondaryColor)
        return appearance
    }
}

/// Uses the colors and distances of the theme, and shows nothing but the code.
public struct PlainMarkdownCodeBlockStyle: MarkdownCodeBlockStyle {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    public func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
        MarkdownCodeBlockAppearance(theme: configuration.theme)
    }
}

extension MarkdownCodeBlockStyle where Self == AutomaticMarkdownCodeBlockStyle {
    /// The colors and distances of the theme, with the language and a button for copying above the code. This is the default.
    public static var automatic: Self { Self() }
}

extension MarkdownCodeBlockStyle where Self == PlainMarkdownCodeBlockStyle {
    /// The colors and distances of the theme, and nothing but the code.
    public static var plain: Self { Self() }
}

extension MarkdownCodeBlockAppearance {
    /// Code without a header that looks like the theme says.
    fileprivate init(theme: MarkdownTheme) {
        self.init(
            background: theme.codeBlock.background,
            cornerRadius: theme.codeBlock.cornerRadius,
            padding: theme.codeBlock.padding,
            textColor: theme.codeBlock.color,
            syntaxColors: theme.codeBlock.syntaxColors,
            header: nil,
        )
    }
}
