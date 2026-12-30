#if !os(watchOS)
import CoreGraphics
import CoreText
import Foundation
import MarkdownRendererCore
import Synchronization

/// The approximate space a cell needs for its text, found by adding up the widths of its characters.
///
/// Laying out every cell of a long table only to find the widest one would take far too long. For most languages, the result is
/// so close that only a few cells have to be laid out to be sure.
struct TableTextMeasurement {
    // MARK: - Public Properties
    /// The width of the longest part that cannot be divided.
    private(set) var longestWord: CGFloat = 0
    /// Whether the width of all characters is known.
    private(set) var isPrecise = true

    /// The width of the longest line if the text only wraps at its own line breaks.
    var width: CGFloat { max(longestLine, line) }

    /// No line of the text is longer than this.
    var maximumWidth: CGFloat {
        isPrecise ? width * 1.02 + 1 : width * 1.35 + 2
    }

    /// A column of this width does not break words.
    var minimumWidth: CGFloat {
        isPrecise ? longestWord * 1.02 + 1 : longestWord * 1.35 + 2
    }

    // MARK: - Private Properties
    private var word: CGFloat = 0
    private var line: CGFloat = 0
    private var longestLine: CGFloat = 0

    // MARK: - Methods
    fileprivate mutating func add(_ character: CGFloat) {
        line += character
        word += character
    }

    fileprivate mutating func endWord() {
        longestWord = max(longestWord, word)
        word = 0
    }

    fileprivate mutating func endLine() {
        endWord()
        longestLine = max(longestLine, line)
        line = 0
    }

    /// - Parameter minimum: The width to which the box can shrink.
    fileprivate mutating func addBox(width boxWidth: CGFloat, minimum: CGFloat) {
        line += boxWidth
        word += minimum
    }

    fileprivate mutating func addCharacters(of text: String, widths: CharacterWidths) {
        var text = text
        text.withUTF8 { bytes in
            var index = 0
            while index < bytes.count {
                let byte = bytes[index]
                switch byte {
                case 0 ..< 0x80:
                    add(widths.table[Int(byte)])
                    if byte == UInt8(ascii: " ") || byte == UInt8(ascii: "-") { endWord() }
                    index += 1
                case 0 ..< 0xE0:
                    add(widths.table[Int(byte & 0x1F) << 6 | Int(bytes[index + 1] & 0x3F)])
                    index += 2
                case 0xE3 ... 0xED:
                    // Chinese, Japanese and Korean. A line can break after every character.
                    add(widths.pointSize)
                    endWord()
                    index += 3
                default:
                    let length = byte < 0xF0 ? 3 : 4
                    add(widths.pointSize * (length == 3 ? 0.65 : 1.3))
                    isPrecise = false
                    index += length
                }
            }
        }
    }
}

/// Estimates the space for the cells of a table.
struct TableTextMeasurer {
    /// The fonts of a cell format. Looking them up takes longer than measuring a short text, so the last one is kept.
    private struct Fonts {
        // MARK: - Public Properties
        let style: ResolvedStyle
        /// Most text has no attributes.
        let plain: CharacterWidths
        var others: [TextTraits: CharacterWidths] = [:]

        // MARK: - Initializers
        init(_ style: ResolvedStyle) {
            self.style = style
            self.plain = style.characterWidths(for: TextTraits())
        }

        // MARK: - Methods
        mutating func widths(for traits: TextTraits) -> CharacterWidths {
            if traits == TextTraits() { return plain }
            if let known = others[traits] { return known }
            let new = style.characterWidths(for: traits)
            others[traits] = new
            return new
        }
    }

    // MARK: - Public Properties
    let attachmentSizes: AttachmentSizes

    // MARK: - Private Properties
    private var fonts: Fonts?
    /// Whether the images of the current cell have no text next to them, so they are not as small as a line.
    private var hasOnlyImages = false

    // MARK: - Initializers
    init(attachmentSizes: AttachmentSizes) {
        self.attachmentSizes = attachmentSizes
    }

    // MARK: - Methods
    mutating func measure(_ cell: [MarkdownInline], format: TableCellFormat) -> TableTextMeasurement {
        var fonts = fonts.flatMap { $0.style === format.measuringStyle ? $0 : nil } ?? Fonts(format.measuringStyle)
        var measurement = TableTextMeasurement()
        hasOnlyImages = cell.containsOnlyImages
        add(cell, traits: TextTraits(), fonts: &fonts, to: &measurement)
        measurement.endWord()
        self.fonts = fonts
        return measurement
    }

    private func add(
        _ inlines: [MarkdownInline],
        traits: TextTraits,
        fonts: inout Fonts,
        to measurement: inout TableTextMeasurement,
    ) {
        let style = fonts.style
        for inline in inlines {
            var traits = traits
            switch inline {
            case .text, .html, .softBreak:
                break
            case .lineBreak:
                measurement.endLine()
                continue
            case let .emphasis(children):
                traits.isItalic = true
                add(children, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case let .strong(children):
                traits.isBold = true
                add(children, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case let .strikethrough(children), let .underline(children):
                add(children, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case let .link(link):
                add(link.content, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case let .subscript(children), let .superscript(children):
                traits.scriptLevel += 1
                add(children, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case .code, .keyboardInput:
                traits.isCode = true
                if style.inlineCodeBackground != nil {
                    // The space for the background on both sides.
                    measurement.add(style.codeMetrics.pointSize)
                }
            case .footnoteReference:
                traits.scriptLevel += 1
            case let .image(image):
                addAttachment(.image(image.source), label: image.label, traits: traits, fonts: &fonts, to: &measurement)
                continue
            case let .math(latex), let .displayMath(latex):
                let source = UnitAttachment.Source.math(latex, .inline, fontSize: style.font(for: traits).font.pointSize)
                addAttachment(source, label: latex, traits: traits, fonts: &fonts, to: &measurement)
                continue
            }
            measurement.addCharacters(of: inline.renderedText, widths: fonts.widths(for: traits))
        }
    }

    private func addAttachment(
        _ source: UnitAttachment.Source,
        label: String,
        traits: TextTraits,
        fonts: inout Fonts,
        to measurement: inout TableTextMeasurement,
    ) {
        if let metrics = attachmentSizes[source] {
            guard case .image = source else {
                return measurement.addBox(width: metrics.size.width, minimum: metrics.size.width)
            }
            let lineHeight = hasOnlyImages ? nil : fonts.style.font(for: traits).font.lineHeight
            let width = fonts.style.style.theme.image.size(for: metrics, width: .infinity, lineHeight: lineHeight).width
            // Images shrink together with their column, but formulas do not.
            measurement.addBox(width: width, minimum: min(width, 3 * fonts.style.bodyMetrics.pointSize))
        } else {
            // The placeholder.
            measurement.add(2 * AttachmentPlaceholder.padding.width)
            var traits = TextTraits()
            if case .math = source { traits.isCode = true }
            measurement.addCharacters(of: label, widths: fonts.widths(for: traits))
        }
    }
}

/// The widths of the characters in a font.
final class CharacterWidths: Sendable {
    // MARK: - Public Properties
    /// The widths of all characters that take up to two bytes in UTF-8: Latin, Greek, Cyrillic, Hebrew and Arabic letters.
    let table: [CGFloat]
    let pointSize: CGFloat

    // MARK: - Initializers
    init(_ font: ResolvedFont) {
        let characters = (0 ..< 0x800).map { UniChar($0) }
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        var advances = [CGSize](repeating: .zero, count: characters.count)
        CTFontGetGlyphsForCharacters(font.ctFont, characters, &glyphs, characters.count)
        CTFontGetAdvancesForGlyphs(font.ctFont, .horizontal, glyphs, &advances, characters.count)

        // The system font is set tighter or looser depending on its size, which the advances do not contain.
        let sample = "The quick brown fox jumps over 1234567890 lazy dogs"
        let sum = sample.utf16.reduce(0) { $0 + advances[Int($1)].width }
        let tracking = (font.width(of: sample) - sum) / CGFloat(sample.utf16.count)
        let pointSize = font.pointSize
        self.pointSize = pointSize
        self.table = zip(glyphs, advances).map { glyph, advance in
            // Characters of another font are about as wide as those of this one.
            glyph == 0 ? pointSize * 0.6 : advance.width == 0 ? 0 : advance.width + tracking
        }
    }
}

extension ResolvedStyle {
    func characterWidths(for traits: TextTraits) -> CharacterWidths {
        if let known = characterWidths.withLock({ $0[traits] }) { return known }
        let new = CharacterWidths(font(for: traits).font)
        characterWidths.withLock { $0[traits] = new }
        return new
    }
}
#endif
