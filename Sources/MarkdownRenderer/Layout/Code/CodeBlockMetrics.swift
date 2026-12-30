#if !os(watchOS)
import CoreGraphics
import CoreText
import Foundation
import MarkdownRendererCore
import SwiftUI

/// The appearance of a code block together with everything the layout needs to know about it.
struct CodeBlockMetrics: Sendable {
    struct Header: Sendable {
        let appearance: MarkdownCodeBlockAppearance.Header
        /// The name to show, or `nil` if there is none.
        let language: String?
        let languageWidth: CGFloat
        let height: CGFloat
        /// The width of the area with the copy button at the trailing edge, or 0 without a button.
        let buttonWidth: CGFloat
        /// The distance between the edges and the language.
        let padding: LayoutUnit.Padding
        /// Whether the header looks like an area of its own, so the code needs the full distance to it.
        var isSeparate: Bool { appearance.background != nil || appearance.separator != nil }
        /// The width with which nothing is cut off.
        var width: CGFloat { padding.leading + languageWidth + max(buttonWidth, padding.trailing) }
    }

    // MARK: - Public Properties
    let appearance: MarkdownCodeBlockAppearance
    /// The colors of the code, without any tokens.
    let colors: CodeColors
    /// The line above the code, or `nil` if there is nothing to show in it.
    let header: Header?

    #if os(tvOS)
    /// tvOS has no pasteboard, so there is nothing a button could copy to.
    static let canCopy = false
    #else
    static let canCopy = true
    #endif

    // MARK: - Initializers
    init(language: String?, style: RenderStyle) {
        let configuration = MarkdownCodeBlockConfiguration(language: language, theme: style.theme)
        self.appearance = style.codeBlockStyle.codeBlockAppearance(configuration: configuration)
        self.colors = CodeColors(
            base: appearance.textColor.map { PlatformColor($0) },
            palette: SyntaxPalette(appearance.syntaxColors(in: style.theme)),
        )

        guard let header = appearance.header else {
            self.header = nil
            return
        }
        let name = header.showsLanguage ? language.map(CodeLanguage.displayName) : nil
        let hasButton = header.showsCopyButton && Self.canCopy
        guard name != nil || hasButton else {
            self.header = nil
            return
        }
        let font = Self.headerFont(for: style)
        let lineHeight = font.lineHeight.rounded(.up)
        // Without a padding, the header would still need some air.
        let padding = (vertical: max(6, appearance.padding.top), trailing: max(6, appearance.padding.trailing))
        self.header = Header(
            appearance: header,
            language: name,
            languageWidth: name.map { font.width(of: $0).rounded(.up) } ?? 0,
            height: lineHeight + (padding.vertical * 4 / 3).rounded(),
            buttonWidth: hasButton ? lineHeight + 2 * padding.trailing : 0,
            padding: LayoutUnit.Padding(leading: appearance.padding.leading, trailing: appearance.padding.trailing),
        )
    }

    // MARK: - Methods
    static func headerFont(for style: RenderStyle) -> ResolvedFont {
        style.bodyFont.withSize(style.bodyFont.pointSize * 0.8)
    }

    /// The distance between the code of a chunk and the edges of the background, or the header.
    func padding(of chunk: MarkdownSegment.CodeChunk) -> LayoutUnit.Padding {
        let hasSpace = header?.isSeparate ?? true
        return LayoutUnit.Padding(
            leading: appearance.padding.leading,
            trailing: appearance.padding.trailing,
            top: chunk.isFirst && hasSpace ? appearance.padding.top : 0,
            bottom: chunk.isLast ? appearance.padding.bottom : 0,
        )
    }
}

/// The colors of code. They never influence its layout, so they can change or arrive later without moving anything.
struct CodeColors: Sendable, Hashable {
    // MARK: - Public Properties
    /// The color of everything else, or `nil` for the color of normal text.
    var base: PlatformColor?
    var palette = SyntaxPalette()
    /// The parts with a color of their own, relative to the beginning of the segment. The later one wins if some overlap.
    var tokens: [MarkdownSyntaxToken] = []

    // MARK: - Methods
    /// Layers look for others with the same colors for every frame, so this leaves out what takes long.
    func hash(into hasher: inout Hasher) {
        hasher.combine(base)
        hasher.combine(tokens.count)
    }
}

/// The colors for the parts of the code.
struct SyntaxPalette: Sendable, Hashable {
    // MARK: - Public Properties
    /// Kinds that look like the code around them are missing.
    private(set) var colors: [MarkdownSyntaxToken.Kind: PlatformColor] = [:]

    var isEmpty: Bool { colors.isEmpty }

    // MARK: - Initializers
    init() {}

    init(_ colors: MarkdownSyntaxColors) {
        for kind in MarkdownSyntaxToken.Kind.allCases {
            self.colors[kind] = colors[kind].map { PlatformColor($0) }
        }
    }
}

/// A part of the text with a color that is not a part of the layout.
struct TextColorSpan: Sendable, Hashable {
    /// The range relative to the beginning of the segment.
    let range: NSRange
    let color: PlatformColor
}
#endif
