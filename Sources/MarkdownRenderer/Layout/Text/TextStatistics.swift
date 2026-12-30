import Foundation
import MarkdownRendererCore

/// Facts about a text that can be found out without laying it out.
struct TextStatistics {
    // MARK: - Public Properties
    /// The number of UTF-16 code units, including the wide ones.
    var length = 0
    /// Chinese, Japanese and Korean characters and emoji, which are about as wide as the font is high.
    var wideLength = 0
    var letterCount = 0
    var rightToLeftLetterCount = 0

    // MARK: - Methods
    /// Whether most letters belong to a right-to-left script. Without any letters, the default decides.
    ///
    /// Counting is better than looking at the first letter, because many Arabic sentences start with an English name.
    func isRightToLeft(default isRightToLeft: Bool) -> Bool {
        letterCount > 0 ? 2 * rightToLeftLetterCount > letterCount : isRightToLeft
    }

    /// - Parameter limit: The number of UTF-8 bytes after which the rest of the text is ignored.
    mutating func add(_ string: String, limit: Int = .max) {
        var string = string
        // Reading the bytes directly keeps this fast enough for documents with a million characters.
        string.withUTF8 { bytes in
            let end = min(bytes.count, limit)
            var index = 0
            while index < end {
                let byte = bytes[index]
                switch byte {
                case 0 ..< 0x80:
                    letterCount += (UInt8(ascii: "a") ... UInt8(ascii: "z")).contains(byte | 0x20) ? 1 : 0
                    length += 1
                    index += 1
                case 0 ..< 0xE0:
                    // Hebrew, Arabic, Syriac and Thaana start with these bytes.
                    rightToLeftLetterCount += (0xD6 ... 0xDF).contains(byte) ? 1 : 0
                    letterCount += 1
                    length += 1
                    index += 2
                case 0 ..< 0xF0:
                    let isRightToLeft = byte == 0xE0 && bytes[index + 1] < 0xA4
                        || byte == 0xEF && (0xAC ... 0xBB).contains(bytes[index + 1])
                    rightToLeftLetterCount += isRightToLeft ? 1 : 0
                    letterCount += 1
                    wideLength += (0xE3 ... 0xED).contains(byte) ? 1 : 0
                    length += 1
                    index += 3
                default:
                    // Two code units that are together about as wide as one Chinese character.
                    wideLength += 1
                    length += 2
                    index += 4
                }
            }
        }
    }
}

extension [MarkdownInline] {
    /// Calls the closure for every piece of text and for every line break, which is passed as `nil`.
    func forEachText(_ body: (_ text: String?, _ isCode: Bool) -> Void) {
        for inline in self {
            switch inline {
            case let .text(text), let .html(text): body(text, false)
            case let .code(text), let .keyboardInput(text): body(text, true)
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children): children.forEachText(body)
            case let .link(link): link.content.forEachText(body)
            case let .image(image): body(image.alternativeText, false)
            case let .math(latex), let .displayMath(latex): body(latex, true)
            case let .footnoteReference(number, _): body(String(number), false)
            case .softBreak: body(" ", false)
            case .lineBreak: body(nil, false)
            }
        }
    }
}

extension MarkdownSegment.Content {
    /// Adds the text that decides about the writing direction. Code and formulas say nothing about the language.
    func addProse(to statistics: inout TextStatistics) {
        var result = statistics
        let add = { (text: String?, isCode: Bool) in
            // The first words are enough to recognize the language.
            if let text, !isCode { result.add(text, limit: 100) }
        }
        switch self {
        case let .paragraph(inlines), let .heading(_, inlines): inlines.forEachText(add)
        case let .table(chunk): chunk.rows.prefix(4).joined().forEach { $0.forEachText(add) }
        case .code, .math, .html, .thematicBreak: break
        }
        statistics = result
    }
}
