#if !os(watchOS)
import CoreText
import Foundation
import MarkdownRendererCore
import SwiftUI
import Synchronization

/// The fonts, colors and metrics derived from a ``RenderStyle``.
///
/// Creating fonts is slow compared to laying out a paragraph, so all units of a style share one instance.
final class ResolvedStyle: Sendable {
    /// Equal for all styles that lay out a segment in the same way. Comparing it is much faster than comparing styles.
    struct ID: Sendable, Hashable {
        /// Covers everything apart from tables and the arrangement of the units.
        let text: Int
        let table: Int
    }

    // MARK: - Public Properties
    let id: ID
    let style: RenderStyle

    let textColor: PlatformColor
    let secondaryColor: PlatformColor
    let quoteColor: PlatformColor
    let headingColor: PlatformColor?
    let linkColor: PlatformColor?
    let underlinesLinks: Bool
    let inlineCodeColor: PlatformColor?
    let inlineCodeBackground: PlatformColor?

    let bodyMetrics: FontMetrics
    let codeMetrics: FontMetrics
    /// The height of every line in a code block, a whole number so that the chunks of a block join without a gap.
    let codeLineHeight: CGFloat
    /// The widths of a digit and of the dot in the markers of ordered lists.
    let digitAdvance: CGFloat
    let periodAdvance: CGFloat
    /// Used to estimate the widths of table columns.
    let characterWidths = Mutex<[TextTraits: CharacterWidths]>([:])

    // MARK: - Private Properties
    private let fonts = Mutex<[TextTraits: VariedFont]>([:])
    private let metrics = Mutex<[Int: FontMetrics]>([:])
    private let codeBlocks = Mutex<[String?: CodeBlockMetrics]>([:])

    // MARK: - Initializers
    init(_ style: RenderStyle, id: ID) {
        let theme = style.theme
        self.id = id
        self.style = style
        self.textColor = PlatformColor(theme.text.color)
        self.secondaryColor = PlatformColor(theme.text.secondaryColor)
        self.quoteColor = PlatformColor(theme.blockQuote.color ?? theme.text.color)
        self.headingColor = theme.headings.color.map { PlatformColor($0) }
        self.linkColor = theme.text.linkColor.map { PlatformColor($0) }
        self.underlinesLinks = theme.text.linkUnderline.isVisible(automatic: style.underlinesLinks)
        self.inlineCodeColor = theme.inlineCode.color.map { PlatformColor($0) }
        self.inlineCodeBackground = theme.inlineCode.background.map { PlatformColor($0) }
        self.bodyMetrics = FontMetrics(style.bodyFont)
        self.codeMetrics = FontMetrics(Self.makeFont(for: TextTraits(role: .codeBlock), style: style).font)
        self.codeLineHeight = codeMetrics.lineHeight.rounded(.up)
        self.digitAdvance = style.bodyFont.width(of: "0123456789") / 10
        self.periodAdvance = style.bodyFont.width(of: ".")
    }

    // MARK: - Methods
    func font(for traits: TextTraits) -> VariedFont {
        // Two threads can create the same font at the same time, which is harmless.
        if let font = fonts.withLock({ $0[traits] }) { return font }
        let font = Self.makeFont(for: traits, style: style)
        fonts.withLock { $0[traits] = font }
        return font
    }

    func headingMetrics(level: Int) -> FontMetrics {
        if let known = metrics.withLock({ $0[level] }) { return known }
        let new = FontMetrics(font(for: TextTraits(role: .heading(level))).font)
        metrics.withLock { $0[level] = new }
        return new
    }

    /// What the style for code blocks decides about blocks with a certain language.
    func codeBlock(language: String?) -> CodeBlockMetrics {
        if let known = codeBlocks.withLock({ $0[language] }) { return known }
        let new = CodeBlockMetrics(language: language, style: style)
        codeBlocks.withLock { $0[language] = new }
        return new
    }

    private static func makeFont(for traits: TextTraits, style: RenderStyle) -> VariedFont {
        let theme = style.theme
        var size = style.bodyFont.pointSize
        var weight: Font.Weight?
        if case let .heading(level) = traits.role {
            let scales = theme.headings.scales
            size *= scales.isEmpty ? 1 : scales[min(max(level, 1), scales.count) - 1]
            weight = theme.headings.weight
        }

        let isCode = traits.role == .codeBlock || traits.isCode
        if isCode {
            size *= traits.role == .codeBlock ? theme.codeBlock.scale : theme.inlineCode.scale
        }
        size *= pow(TextTraits.scriptScale, CGFloat(min(traits.scriptLevel, TextTraits.maximumScriptLevel)))

        // The design is not part of the resolved font, because the modifier `fontDesign(_:)` of a view would replace it.
        let base: ResolvedFont =
            if isCode {
                style.resolve(.system(size: size, weight: weight ?? .regular)).withDesign(.monospaced)
            } else if let weight, let design = theme.headings.design {
                style.resolve(.system(size: size, weight: weight)).withDesign(design)
            } else if let weight {
                style.bodyFont.withWeight(weight.coreTextValue, size: size)
            } else {
                style.bodyFont.withSize(size)
            }
        let isBoldHeading = (weight?.coreTextValue ?? 0) >= Font.Weight.semibold.coreTextValue
        return base.varied(isBold: traits.isBold || isBoldHeading, isItalic: traits.isItalic)
    }
}

/// The properties of a piece of text that select its font.
struct TextTraits: Sendable, Hashable {
    enum Role: Sendable, Hashable {
        case body
        case heading(Int)
        case codeBlock
    }

    /// The size of subscripts and superscripts relative to the text they belong to.
    static let scriptScale: CGFloat = 0.7
    /// Text that is nested deeper does not become smaller, because nobody could read it.
    static let maximumScriptLevel = 2

    var role = Role.body
    var isBold = false
    var isItalic = false
    var isCode = false
    /// The number of subscripts and superscripts around the text.
    var scriptLevel = 0
}

struct FontMetrics: Sendable, Hashable {
    // MARK: - Public Properties
    let pointSize: CGFloat
    let lineHeight: CGFloat
    let ascent: CGFloat
    let descent: CGFloat
    let capHeight: CGFloat
    let xHeight: CGFloat
    /// The mean width of a character in running text, including spaces.
    let averageAdvance: CGFloat

    // MARK: - Initializers
    init(_ font: ResolvedFont) {
        // The letters occur about as often as in English and other Western European languages.
        let sample = "The answer depends on how the data is stored, since each request reads only a small part of it. " +
            "You can also change the order of the items and use a different value for every group."
        self.pointSize = font.pointSize
        self.lineHeight = font.lineHeight
        self.ascent = font.ascent
        self.descent = font.descent
        self.capHeight = CTFontGetCapHeight(font.ctFont)
        self.xHeight = CTFontGetXHeight(font.ctFont)
        self.averageAdvance = max(0.1, font.width(of: sample) / CGFloat(sample.utf16.count))
    }
}
#endif
