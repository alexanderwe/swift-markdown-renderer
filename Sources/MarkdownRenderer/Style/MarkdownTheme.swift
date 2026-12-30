public import SwiftUI

/// The colors, fonts and distances used to render a Markdown document.
///
/// Fonts that are not set explicitly follow the font of the view, so `.font(_:)` and Dynamic Type keep working.
public struct MarkdownTheme: Sendable, Hashable {
    // MARK: - Public Properties
    public static let `default` = MarkdownTheme()

    public var text = Text()
    public var headings = Headings()
    public var inlineCode = InlineCode()
    public var codeBlock = CodeBlock()
    public var blockQuote = BlockQuote()
    public var list = List()
    public var image = Image()

    /// The distance between two blocks.
    public var blockSpacing: CGFloat = 12

    /// The line of a thematic break, which is written as `---`.
    public var thematicBreak = MarkdownStroke.separator

    // MARK: - Initializers
    public init() {}
}

extension MarkdownTheme {
    /// The colors of the text, and how links look.
    public struct Text: Sendable, Hashable {
        // MARK: - Public Properties
        public var color = Color.primary
        public var secondaryColor = Color.secondary

        /// The color of links, or `nil` to use the tint of the view. On macOS, `nil` stands for the accent color.
        public var linkColor: Color?

        /// Whether links are underlined.
        public var linkUnderline = LinkUnderline.automatic

        // MARK: - Initializers
        public init() {}
    }

    /// Defines when links are underlined.
    public enum LinkUnderline: Sendable, Hashable {
        /// Only if the user has turned on Show Borders (Button Shapes in older versions) or Differentiate Without Color in the
        /// accessibility settings, and always on tvOS.
        case automatic
        case always
        case never
    }

    /// The size, weight and color of headings.
    public struct Headings: Sendable, Hashable {
        // MARK: - Public Properties
        /// The font sizes for level 1 to 6 relative to the size of the body font.
        public var scales: [CGFloat] = [1.6, 1.4, 1.2, 1.1, 1, 1]
        public var weight = Font.Weight.semibold

        /// The font design, or `nil` to use the design of the body font.
        public var design: Font.Design?
        public var color: Color?

        /// Additional space above a heading that is not the first block.
        public var spacingBefore: CGFloat = 8

        // MARK: - Initializers
        public init() {}
    }

    /// The look of code within a line of text.
    public struct InlineCode: Sendable, Hashable {
        // MARK: - Public Properties
        /// The font size relative to the surrounding text.
        public var scale: CGFloat = 0.92
        public var color: Color?
        public var background: Color? = Color.markdownFill

        // MARK: - Initializers
        public init() {}
    }

    /// The look of code blocks. A ``MarkdownCodeBlockStyle`` can replace all of it except the size of the font.
    public struct CodeBlock: Sendable, Hashable {
        // MARK: - Public Properties
        /// The font size relative to the body font.
        public var scale: CGFloat = 0.88
        public var color: Color?

        /// The colors of keywords, strings and so on. Without a ``MarkdownSyntaxHighlighter``, the code has only one color.
        public var syntaxColors = MarkdownSyntaxColors()
        public var background = Color.markdownFill
        public var cornerRadius: CGFloat = 10
        /// The distance between the code and the edges.
        public var padding = MarkdownCodeBlockAppearance.defaultPadding

        // MARK: - Initializers
        public init() {}

        // MARK: - Methods
        public func hash(into hasher: inout Hasher) {
            hasher.combine(scale)
            hasher.combine(color)
            hasher.combine(syntaxColors)
            hasher.combine(background)
            hasher.combine(cornerRadius)
            hasher.combine(padding)
        }
    }

    /// The look of quotes and of the bar next to them.
    public struct BlockQuote: Sendable, Hashable {
        // MARK: - Public Properties
        public var color: Color? = Color.secondary
        public var barColor = Color.secondary.opacity(0.4)
        public var barWidth: CGFloat = 3
        public var indentation: CGFloat = 14

        // MARK: - Initializers
        public init() {}
    }

    /// The size of images, and what surrounds them.
    public struct Image: Sendable, Hashable {
        // MARK: - Public Properties
        /// The largest height of an image that is not part of a line of text. The width is limited by the text.
        public var maximumHeight: CGFloat = 400

        /// The largest height of an image within a line of text, such as an icon, relative to the height of the line.
        public var inlineScale: CGFloat = 1.5

        /// The radius of the corners, which is smaller for small images.
        public var cornerRadius: CGFloat = 10

        /// The space for an image that is still loading.
        ///
        /// The text moves if the image turns out to have a different size, so choose the usual one if you know it.
        public var placeholderSize = CGSize(width: 240, height: 160)

        /// Whether people can pause and play an animated image with a button in its corner.
        ///
        /// The button appears on images that stand on their own and are large enough for it. If the image is also a link, the
        /// rest of it still opens the link. On a Mac, the button shows up when the pointer is over the image, and stays while
        /// the image is paused. On tvOS and watchOS, images have no button.
        public var showsPlaybackButton = true

        // MARK: - Initializers
        public init() {}
    }

    /// The distances in lists, and the color of their markers.
    public struct List: Sendable, Hashable {
        // MARK: - Public Properties
        /// The width reserved for the markers of every level.
        public var indentation: CGFloat = 26

        /// The distance between two items of a list that has no blank lines between its items.
        public var itemSpacing: CGFloat = 4
        public var markerColor: Color? = Color.secondary

        // MARK: - Initializers
        public init() {}
    }
}

extension Color {
    /// The background of code and of table rows, which is stronger with increased contrast.
    static var markdownFill: Color {
        #if os(iOS) || os(visionOS)
        Color(uiColor: .tertiarySystemFill)
        #else
        Color.secondary.opacity(0.15)
        #endif
    }
}

extension MarkdownTheme.LinkUnderline {
    /// - Parameter automatic: What to do if the theme leaves the decision to the system, see ``AccessibilityPreferences``.
    func isVisible(automatic: Bool) -> Bool {
        switch self {
        case .automatic: automatic
        case .always: true
        case .never: false
        }
    }
}
