/// Hides parts of the source from cmark behind control characters.
///
/// cmark would destroy LaTeX: it removes backslashes, turns `_` into emphasis and splits table cells at `|`.
/// Every hidden byte is replaced by exactly one control character, so all source offsets stay valid, and the original text
/// can be restored from the result alone. Control characters that are part of the source cannot be displayed anyway.
/// They become `U+FFFD`, as CommonMark demands for NUL, and therefore never look like a hidden byte.
enum SourceMask {
    /// The delimiters around a formula.
    enum Delimiter: UInt8 {
        case dollar = 0
        case doubleDollar = 6
        case parenthesis = 7
        case bracket = 8

        /// The number of bytes before and after the LaTeX source.
        var length: Int { self == .dollar ? 1 : 2 }

        /// Whether the formula is meant to stand on its own line.
        var isDisplay: Bool { self == .doubleDollar || self == .bracket }

        var opening: String {
            switch self {
            case .dollar: "$"
            case .doubleDollar: "$$"
            case .parenthesis: "\\("
            case .bracket: "\\["
            }
        }

        var closing: String {
            switch self {
            case .dollar: "$"
            case .doubleDollar: "$$"
            case .parenthesis: "\\)"
            case .bracket: "\\]"
            }
        }
    }

    enum Piece: Equatable {
        case text(String)
        case formula(latex: String, isDisplay: Bool)
    }

    // MARK: - Public Properties
    /// The first and the last byte of a formula. Other delimiters follow or precede them.
    static let open: UInt8 = 1
    static let close: UInt8 = 2
    /// Stands for `^` in `^[`, which starts an attribute in swift-cmark but means nothing in CommonMark.
    static let caret: UInt8 = 3
    /// Stands for a control character of the source.
    static let invalid: UInt8 = 4
    /// Stands for a byte that is not shown at all.
    static let omitted: UInt8 = 5

    // MARK: - Private Properties
    /// The bytes with a meaning in Markdown. They are only hidden inside formulas.
    private static let special = Array("\n\r\t \\&_*[]<>~|:w@".utf8)
    private static let firstSpecial: UInt8 = 14

    /// Maps the bytes of a formula to the bytes that hide them.
    private static let hidden: [UInt8] = {
        var table = Array(0 ... UInt8.max)
        for (index, byte) in special.enumerated() {
            table[Int(byte)] = firstSpecial + UInt8(index)
        }
        return table
    }()

    // MARK: - Methods

    // MARK: Hiding
    /// Hides everything apart from formulas, or returns `nil` if there is nothing to hide.
    static func mask(_ source: UnsafeBufferPointer<UInt8>) -> [UInt8]? {
        var result: [UInt8]?
        for index in source.indices {
            let byte = source[index]
            if byte < 0x20 {
                guard byte < 0x09 || byte > 0x0D else { continue }
                result = result ?? Array(source)
                result?[index] = invalid
            } else if byte == UInt8(ascii: "^"), index + 1 < source.count, source[index + 1] == UInt8(ascii: "[") {
                result = result ?? Array(source)
                result?[index] = caret
            }
        }
        return result
    }

    /// Hides a formula including its delimiters. The bytes in `prefixes` belong to surrounding lists and quotes.
    static func maskFormula(_ range: Range<Int>, _ delimiter: Delimiter, prefixes: [Range<Int>], in bytes: inout [UInt8]) {
        for index in range.lowerBound + delimiter.length ..< range.upperBound - delimiter.length {
            bytes[index] = hidden[Int(bytes[index])]
        }
        for prefix in prefixes {
            omit(prefix, in: &bytes)
        }
        bytes[range.lowerBound] = open
        bytes[range.upperBound - 1] = close
        if delimiter.length == 2 {
            bytes[range.lowerBound + 1] = delimiter.rawValue
            bytes[range.upperBound - 2] = delimiter.rawValue
        }
    }

    static func omit(_ range: Range<Int>, in bytes: inout [UInt8]) {
        for index in range {
            bytes[index] = omitted
        }
    }

    // MARK: Restoring
    /// Restores the original text, with formulas as they were written.
    static func unmask(_ bytes: UnsafeBufferPointer<UInt8>) -> String {
        guard bytes.contains(where: { $0 < 0x20 }) else { return String(decoding: bytes, as: UTF8.self) }
        var result: [UInt8] = []
        result.reserveCapacity(bytes.count)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            let next = index + 1 < bytes.count ? Delimiter(rawValue: bytes[index + 1]) : nil
            index += 1
            if byte == open {
                result.append(contentsOf: (next ?? .dollar).opening.utf8)
                index += (next ?? .dollar).length - 1
            } else if byte == close {
                result.append(contentsOf: Delimiter.dollar.closing.utf8)
            } else if let delimiter = Delimiter(rawValue: byte) {
                // An opening delimiter is handled above, so this one closes a formula.
                result.append(contentsOf: delimiter.closing.utf8)
                index += 1
            } else {
                appendUnmasked(byte, to: &result)
            }
        }
        return String(decoding: result, as: UTF8.self)
    }

    /// Restores the original text and separates it from the formulas.
    static func pieces(_ bytes: UnsafeBufferPointer<UInt8>) -> [Piece] {
        var result: [Piece] = []
        var textStart = 0
        var index = 0

        func appendText(upTo end: Int) {
            let text = unmask(UnsafeBufferPointer(rebasing: bytes[textStart ..< end]))
            if !text.isEmpty {
                result.append(.text(text))
            }
        }

        while let formula = nextFormula(in: bytes, from: index) {
            appendText(upTo: formula.range.lowerBound)
            result.append(.formula(latex: formula.latex, isDisplay: formula.delimiter.isDisplay))
            index = formula.range.upperBound
            textStart = index
        }
        appendText(upTo: bytes.count)
        return result
    }

    static func nextFormula(
        in bytes: UnsafeBufferPointer<UInt8>,
        from start: Int,
    ) -> (range: Range<Int>, delimiter: Delimiter, latex: String)? {
        guard let lower = bytes[start...].firstIndex(of: open),
              let upper = bytes[lower...].firstIndex(of: close)
        else { return nil }
        let delimiter = Delimiter(rawValue: bytes[lower + 1]) ?? .dollar
        var latex: [UInt8] = []
        for index in lower + delimiter.length ..< max(lower + delimiter.length, upper + 1 - delimiter.length) {
            appendUnmasked(bytes[index], to: &latex)
        }
        return (lower ..< upper + 1, delimiter, String(decoding: latex, as: UTF8.self).trimmed())
    }

    private static func appendUnmasked(_ byte: UInt8, to result: inout [UInt8]) {
        switch byte {
        case caret: result.append(UInt8(ascii: "^"))
        case invalid: result.append(contentsOf: "\u{FFFD}".utf8)
        case omitted: break
        case firstSpecial ..< firstSpecial + UInt8(special.count): result.append(special[Int(byte - firstSpecial)])
        default: result.append(byte)
        }
    }
}

extension String {
    /// The string without white space at its ends.
    func trimmed() -> String {
        guard let first = firstIndex(where: { !$0.isWhitespace }), let last = lastIndex(where: { !$0.isWhitespace }) else {
            return ""
        }
        return String(self[first ... last])
    }
}
