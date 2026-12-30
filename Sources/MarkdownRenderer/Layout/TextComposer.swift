#if !os(watchOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
import SwiftUI

#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// The attributed text of a segment and everything that is not drawn by TextKit itself.
struct ComposedText {
    /// A span of inline code, which gets a background.
    struct CodeSpan {
        let range: NSRange
        /// The width without line breaks and added space.
        let width: CGFloat
        let ascent: CGFloat
        let descent: CGFloat
        /// How far the text is above the baseline of the line.
        let baselineOffset: CGFloat
        /// The distance between the text and the edge of the background.
        let padding: CGFloat
    }

    var string: NSAttributedString
    /// The color of text without a color of its own.
    var color: PlatformColor?
    /// The height of a line without content.
    var emptyLineHeight: CGFloat
    /// Replaces the baseline of the first line for the marker of a list item, which belongs next to the top of an image.
    var firstBaseline: CGFloat?
    /// Whether all lines are as high as an empty one.
    var hasEqualLineHeights = false
    var isRightToLeft = false
    /// Whether the text starts at the left edge and wraps at the given width only.
    var isLeftAligned = true
    var links: [UnitLink] = []
    /// Links without a color of their own, which are drawn with the tint of the view.
    var tintedRanges: [NSRange] = []
    var codeSpans: [CodeSpan] = []
    var codeBackground: PlatformColor?
}

/// Converts segments into attributed strings.
///
/// The characters always match the part of ``MarkdownDocument/text`` the segment stands for. Selections, copying and
/// accessibility depend on that.
struct TextComposer {
    // MARK: - Public Properties
    let style: ResolvedStyle
    let isQuoted: Bool
    let isRightToLeft: Bool
    /// The available width, which limits the size of images.
    let width: CGFloat
    let attachmentSizes: AttachmentSizes

    var baseColor: PlatformColor {
        isQuoted ? style.quoteColor : style.textColor
    }

    // MARK: - Methods
    func paragraph(_ inlines: [MarkdownInline]) -> ComposedText {
        compose(TextTraits(), color: baseColor) { builder in
            builder.hasOnlyImages = inlines.containsOnlyImages
            builder.append(inlines)
        }
    }

    func heading(level: Int, _ inlines: [MarkdownInline]) -> ComposedText {
        compose(TextTraits(role: .heading(level)), color: style.headingColor ?? baseColor) { $0.append(inlines) }
    }

    func displayMath(_ latex: String) -> ComposedText {
        compose(TextTraits(), color: baseColor, alignment: .center) { $0.append(latex: latex, style: .display) }
    }

    func code(_ code: String) -> ComposedText {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = .leftToRight
        paragraph.alignment = .left
        // Equal heights look better than lines that grow with every emoji, and the height is known without a layout.
        paragraph.minimumLineHeight = style.codeLineHeight
        paragraph.maximumLineHeight = style.codeLineHeight
        paragraph.tabStops = []
        paragraph.defaultTabInterval = 4 * style.codeMetrics.averageAdvance
        let string = NSAttributedString(string: code, attributes: [
            .font: style.font(for: TextTraits(role: .codeBlock)).font.platformFont,
            .foregroundColor: style.textColor,
            .paragraphStyle: paragraph,
        ])
        // The style for code blocks can replace the color, see ``CodeColors``.
        return ComposedText(
            string: string,
            color: style.textColor,
            emptyLineHeight: style.codeLineHeight,
            hasEqualLineHeights: true,
        )
    }

    func html(_ html: String) -> ComposedText {
        let paragraph = NSMutableParagraphStyle()
        paragraph.baseWritingDirection = .leftToRight
        paragraph.alignment = .left
        let string = NSAttributedString(string: html, attributes: [
            .font: style.font(for: TextTraits(role: .codeBlock)).font.platformFont,
            .foregroundColor: style.secondaryColor,
            .paragraphStyle: paragraph,
        ])
        return ComposedText(string: string, emptyLineHeight: style.codeMetrics.lineHeight)
    }

    func compose(
        _ traits: TextTraits,
        color: PlatformColor,
        alignment: TextAlignment? = nil,
        content: (inout InlineBuilder) -> Void,
    ) -> ComposedText {
        var builder = InlineBuilder(composer: self, traits: traits, color: color)
        content(&builder)
        return builder.finish(alignment: alignment ?? style.style.alignment)
    }
}

/// Collects the text and the attributes of nested inline elements.
struct InlineBuilder {
    private struct Run {
        let range: NSRange
        let attributes: [NSAttributedString.Key: Any]
    }

    // MARK: - Public Properties
    /// Whether there is no text next to the images, so that they can be as large as the theme permits.
    var hasOnlyImages = false

    // MARK: - Private Properties
    private let composer: TextComposer
    private var traits: TextTraits
    private var color: PlatformColor
    private var isStruckThrough = false
    private var isUnderlined = false
    /// How far subscripts and superscripts are above the baseline of the line.
    private var baselineOffset: CGFloat = 0

    private var text = ""
    private var length = 0
    private var runs: [Run] = []
    private var links: [UnitLink] = []
    private var tintedRanges: [NSRange] = []
    private var codeSpans: [ComposedText.CodeSpan] = []

    // MARK: - Initializers
    init(composer: TextComposer, traits: TextTraits, color: PlatformColor) {
        self.composer = composer
        self.traits = traits
        self.color = color
    }

    // MARK: - Methods

    // MARK: Elements
    mutating func append(_ inlines: [MarkdownInline]) {
        for inline in inlines {
            append(inline)
        }
    }

    private mutating func append(_ inline: MarkdownInline) {
        switch inline {
        case let .text(text):
            append(text)
        case let .code(code), let .keyboardInput(code):
            append(code: code)
        case let .html(html):
            with(\.color, composer.style.secondaryColor) { $0.append(html) }
        case let .emphasis(children):
            with(\.traits.isItalic, true) { $0.append(children) }
        case let .strong(children):
            with(\.traits.isBold, true) { $0.append(children) }
        case let .strikethrough(children):
            with(\.isStruckThrough, true) { $0.append(children) }
        case let .underline(children):
            with(\.isUnderlined, true) { $0.append(children) }
        case let .subscript(children):
            appendScript(isRaised: false) { $0.append(children) }
        case let .superscript(children):
            appendScript(isRaised: true) { $0.append(children) }
        case let .link(link):
            append(link)
        case let .image(image):
            append(.image(image.source), label: image.label)
        case let .math(latex), let .displayMath(latex):
            append(latex: latex, style: .inline)
        case let .footnoteReference(number, _):
            appendScript(isRaised: true) { $0.append(String(number)) }
        case .softBreak:
            append(" ")
        case .lineBreak:
            append(MarkdownInline.lineSeparator)
        }
    }

    mutating func append(_ string: String, extra: [NSAttributedString.Key: Any] = [:]) {
        guard !string.isEmpty else { return }
        let range = NSRange(location: length, length: string.utf16.count)
        text += string
        length += range.length
        let font = composer.style.font(for: traits)
        var attributes: [NSAttributedString.Key: Any] = [.font: font.font.platformFont, .foregroundColor: color]
        if font.needsOutline {
            // A negative width, in percent of the font size, fills the glyphs in addition to the outline.
            attributes[.strokeWidth] = -3
        }
        if baselineOffset != 0 {
            attributes[.baselineOffset] = baselineOffset
        }
        if isStruckThrough {
            attributes[.strikethroughStyle] = NSUnderlineStyle.single.rawValue
        }
        if isUnderlined, string != MarkdownInline.attachmentCharacter {
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }
        runs.append(Run(range: range, attributes: attributes.merging(extra) { $1 }))
    }

    /// Appends a subscript or a superscript.
    private mutating func appendScript(isRaised: Bool, content: (inout Self) -> Void) {
        let font = composer.style.font(for: traits).font
        let offset =
            if isRaised {
                // The smaller text ends where the surrounding text ends, so it does not push the line down.
                (font.ascent * (1 - TextTraits.scriptScale)).rounded(.down)
            } else {
                // Without making the line much higher, this is far enough to be recognized.
                -(font.pointSize * 0.12).rounded(.up)
            }
        with(\.baselineOffset, baselineOffset + offset) { builder in
            builder.with(\.traits.scriptLevel, builder.traits.scriptLevel + 1, body: content)
        }
    }

    private mutating func append(code: String) {
        let start = length
        let codeColor = composer.style.inlineCodeColor ?? color
        with(\.traits.isCode, true) { builder in
            builder.with(\.color, codeColor) { $0.append(code) }
        }
        guard composer.style.inlineCodeBackground != nil, length > start else { return }
        var codeTraits = traits
        codeTraits.isCode = true
        let font = composer.style.font(for: codeTraits).font
        codeSpans.append(ComposedText.CodeSpan(
            range: NSRange(location: start, length: length - start),
            width: font.width(of: code),
            ascent: font.ascent,
            descent: font.descent,
            baselineOffset: baselineOffset,
            padding: (font.pointSize * 0.25).rounded(),
        ))
    }

    private mutating func append(_ link: MarkdownLink) {
        let start = length
        let (linkColor, isUnderlined) = (composer.style.linkColor, isUnderlined || composer.style.underlinesLinks)
        with(\.color, linkColor ?? color) { builder in
            builder.with(\.isUnderlined, isUnderlined) { $0.append(link.content) }
        }
        guard length > start else { return }
        let range = NSRange(location: start, length: length - start)
        links.append(UnitLink(destination: link.destination, range: range))
        if linkColor == nil {
            tintedRanges.append(range)
        }
    }

    // MARK: Attachments
    mutating func append(latex: String, style: MarkdownMathConfiguration.Style) {
        let size = composer.style.font(for: traits).font.pointSize
        append(.math(latex, style, fontSize: size), label: latex)
    }

    private mutating func append(_ source: UnitAttachment.Source, label: String) {
        var attributes: [NSAttributedString.Key: Any] = [.attachment: box(for: source, label: label)]
        if hasOnlyImages {
            // The line would otherwise be higher than an image, because it also has room for letters.
            attributes[.font] = composer.style.style.bodyFont.withSize(1).platformFont
        }
        append(MarkdownInline.attachmentCharacter, extra: attributes)
    }

    private func box(for source: UnitAttachment.Source, label: String) -> AttachmentBox {
        guard var metrics = composer.attachmentSizes[source] else { return placeholder(for: source, label: label) }
        switch source {
        case .image:
            return box(for: source, label: label, image: metrics)
        case .math(_, .inline, _):
            // Smaller formulas are hardly readable.
            let scale = max(0.6, min(1, composer.width / metrics.size.width))
            metrics.size = CGSize(width: metrics.size.width * scale, height: metrics.size.height * scale)
            metrics.descent *= scale
        case .math(_, .display, _):
            // Scrolls instead.
            break
        }
        return AttachmentBox(source: source, label: label, metrics: metrics)
    }

    private func box(for source: UnitAttachment.Source, label: String, image: AttachmentMetrics) -> AttachmentBox {
        let theme = composer.style.style.theme.image
        let font = composer.style.font(for: traits).font
        let size = theme.size(for: image, width: composer.width, lineHeight: hasOnlyImages ? nil : font.lineHeight)
        // An image within a text is centered next to the capital letters.
        let descent = hasOnlyImages ? 1 : (size.height - CTFontGetCapHeight(font.ctFont)) / 2
        let metrics = AttachmentMetrics(size: size, descent: descent, isLoading: image.isLoading)
        return AttachmentBox(source: source, label: label, metrics: metrics, cornerRadius: theme.cornerRadius(for: size))
    }

    /// Shows the alternative text or the LaTeX source, with line breaks if necessary.
    private func placeholder(for source: UnitAttachment.Source, label: String) -> AttachmentBox {
        var labelTraits = traits
        if case .math = source {
            labelTraits.isCode = true
            labelTraits.isItalic = false
        }
        let font = composer.style.font(for: labelTraits).font
        let padding = AttachmentPlaceholder.padding
        let content = TextUnitContent(
            ComposedText(
                string: NSAttributedString(string: label, attributes: [
                    .font: font.platformFont,
                    .foregroundColor: composer.style.secondaryColor,
                ]),
                emptyLineHeight: font.lineHeight,
            ),
            width: max(1, composer.width - 2 * padding.width),
        )
        let size = CGSize(
            // An image without a description still needs a visible box.
            width: max(content.size.width, font.pointSize) + 2 * padding.width,
            height: content.size.height + 2 * padding.height,
        )
        // All lines have the same height, so this puts the last one on the baseline of the surrounding text.
        let descent = font.lineHeight - content.firstBaseline + padding.height
        return AttachmentBox(
            source: source,
            label: label,
            metrics: AttachmentMetrics(size: size, descent: descent),
            placeholder: content,
        )
    }

    // MARK: Result
    func finish(alignment: TextAlignment) -> ComposedText {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = composer.style.style.lineSpacing
        paragraph.baseWritingDirection = composer.isRightToLeft ? .rightToLeft : .leftToRight
        paragraph.lineBreakStrategy = .hangulWordPriority
        paragraph.alignment =
            switch alignment {
            case .leading: composer.isRightToLeft ? .right : .left
            case .center: .center
            case .trailing: composer.isRightToLeft ? .left : .right
            }
        if let first = codeSpans.first, first.range.location == 0, !composer.isRightToLeft {
            // The background starts at the edge of the text and not outside of it.
            paragraph.firstLineHeadIndent = first.padding
        }

        let string = NSMutableAttributedString(string: text)
        string.beginEditing()
        for run in runs {
            string.setAttributes(run.attributes, range: run.range)
        }
        string.addAttribute(.paragraphStyle, value: paragraph, range: NSRange(location: 0, length: length))
        for span in codeSpans {
            addSpace(around: span, in: string)
        }
        string.endEditing()

        return ComposedText(
            string: string,
            color: color,
            emptyLineHeight: composer.style.font(for: traits).font.lineHeight,
            firstBaseline: hasOnlyImages ? composer.style.font(for: traits).font.ascent : nil,
            isRightToLeft: composer.isRightToLeft,
            isLeftAligned: paragraph.alignment == .left,
            links: links,
            tintedRanges: tintedRanges,
            codeSpans: codeSpans,
            codeBackground: composer.style.inlineCodeBackground,
        )
    }

    /// Makes room for the padding of the background, because the text itself must not contain additional spaces.
    ///
    /// Kerning always adds space to the right of a glyph, even in right-to-left text.
    private func addSpace(around span: ComposedText.CodeSpan, in string: NSMutableAttributedString) {
        let neighbor = composer.isRightToLeft ? NSMaxRange(span.range) : span.range.location - 1
        for index in [NSMaxRange(span.range) - 1, neighbor] where index >= 0 && index < length {
            string.addAttribute(.kern, value: span.kern, range: string.mutableString.rangeOfComposedCharacterSequence(at: index))
        }
    }

    /// Changes a property while the closure adds nested elements.
    private mutating func with<Value>(
        _ keyPath: WritableKeyPath<Self, Value>,
        _ value: Value,
        body: (inout Self) -> Void,
    ) {
        let previous = self[keyPath: keyPath]
        self[keyPath: keyPath] = value
        body(&self)
        self[keyPath: keyPath] = previous
    }
}
#endif
