public import SwiftUI

/// Defines how code blocks look.
///
/// A style describes the appearance with values instead of views. The code is therefore still drawn natively: it takes part in
/// the selection of the document and scrolls horizontally if it is too wide.
///
/// ```swift
/// struct TerminalCodeBlockStyle: MarkdownCodeBlockStyle {
///     func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
///         .init(
///             background: .black,
///             textColor: .green,
///             header: .init(color: .gray, showsLanguage: configuration.language != "sh"),
///         )
///     }
/// }
/// ```
///
/// Styles are evaluated on background threads and are part of the layout cache key, hence `Sendable` and `Hashable`.
/// Structures get the `Hashable` conformance for free if all their properties are hashable.
public protocol MarkdownCodeBlockStyle: Sendable, Hashable {
    typealias CodeBlockConfiguration = MarkdownCodeBlockConfiguration

    /// Returns how a code block looks.
    func codeBlockAppearance(configuration: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance
}

/// The properties of a code block a style can base its decisions on.
public struct MarkdownCodeBlockConfiguration: Sendable, Hashable {
    /// The language as it is written after the opening fence, for example `swift`, or `nil` if there is none.
    public let language: String?

    /// The theme of the document.
    ///
    /// The colors and distances in ``MarkdownTheme/codeBlock-swift.property`` are what ``AutomaticMarkdownCodeBlockStyle``
    /// starts with. They only have an effect on a style that uses them.
    public let theme: MarkdownTheme
}

/// The appearance of a code block.
///
/// The size of the font is a part of the theme, see ``MarkdownTheme/CodeBlock-swift.struct/scale``.
public struct MarkdownCodeBlockAppearance: Sendable, Hashable {
    /// The line above the code with the name of the language and a button that copies the code.
    ///
    /// The header is not a part of the text, so it can neither be selected nor copied. A code block has none if there is nothing
    /// to show in it. There is no button on tvOS and watchOS.
    public struct Header: Sendable, Hashable {
        // MARK: - Public Properties
        public var background: Color?
        /// The color of the language and the button.
        public var color: Color
        public var showsLanguage: Bool
        public var showsCopyButton: Bool
        /// The line between the header and the code.
        public var separator: MarkdownStroke?

        // MARK: - Initializers
        public init(
            background: Color? = nil,
            color: Color = .secondary,
            showsLanguage: Bool = true,
            showsCopyButton: Bool = true,
            separator: MarkdownStroke? = nil,
        ) {
            self.background = background
            self.color = color
            self.showsLanguage = showsLanguage
            self.showsCopyButton = showsCopyButton
            self.separator = separator
        }
    }

    // MARK: - Public Properties
    public static let defaultPadding = EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)

    public var background: Color?
    public var border: MarkdownStroke?
    public var cornerRadius: CGFloat
    /// The distance between the code and the edges.
    public var padding: EdgeInsets

    /// The color of the code, or `nil` to use the color of normal text.
    public var textColor: Color?

    /// The colors of keywords, strings and so on.
    ///
    /// `nil` stands for those of the theme. If the style has a ``textColor`` of its own, the whole code has this one, because the
    /// theme does not know the background.
    public var syntaxColors: MarkdownSyntaxColors?

    /// The line above the code, or `nil` for code without one.
    public var header: Header?

    // MARK: - Initializers
    public init(
        background: Color? = nil,
        border: MarkdownStroke? = nil,
        cornerRadius: CGFloat = 10,
        padding: EdgeInsets = Self.defaultPadding,
        textColor: Color? = nil,
        syntaxColors: MarkdownSyntaxColors? = nil,
        header: Header? = Header(),
    ) {
        self.background = background
        self.border = border
        self.cornerRadius = cornerRadius
        self.padding = padding
        self.textColor = textColor
        self.syntaxColors = syntaxColors
        self.header = header
    }

    // MARK: - Methods
    public func hash(into hasher: inout Hasher) {
        hasher.combine(background)
        hasher.combine(border)
        hasher.combine(cornerRadius)
        hasher.combine(padding)
        hasher.combine(textColor)
        hasher.combine(syntaxColors)
        hasher.combine(header)
    }

    /// The colors of the parts of the code, in a certain theme.
    func syntaxColors(in theme: MarkdownTheme) -> MarkdownSyntaxColors {
        syntaxColors ?? (textColor == nil ? theme.codeBlock.syntaxColors : .plain)
    }
}
