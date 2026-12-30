/// Closes emphasis, code, tags, links and images in the last paragraph of a source that is still being received.
///
/// This follows the rules of CommonMark for delimiters, but only to find out which of them are still open at the end.
struct InlineClosing {
    private struct Delimiter {
        let character: UInt8
        let position: Int
        let length: Int
        let canClose: Bool
        /// The number of characters that are not matched yet.
        var remaining: Int
        /// The name of the element if this is an opening tag. No other delimiter begins with the character of a tag.
        var tagName: String?

        var isMatched: Bool { remaining <= 0 }

        var closing: [UInt8] {
            tagName.map { Array("</\($0)>".utf8) } ?? Array(repeating: character, count: remaining)
        }
    }

    private struct Bracket {
        /// The offset of `[` or `![`.
        let position: Int
        let isImage: Bool
        /// The number of open delimiters in front of the bracket.
        let delimiterCount: Int
    }

    private enum CharacterKind {
        case space
        case punctuation
        case other
    }

    // MARK: - Private Properties
    /// The number of bytes behind a `[` after which it is not likely to begin a link anymore.
    private static let maximumLinkTextLength = 200

    /// The number of open delimiters that are compared with a closing one, which limits the effort for hostile input.
    private static let maximumDepth = 100

    private let text: ArraySlice<UInt8>
    private let findsFormulas: Bool
    private let findsTags: Bool
    /// The end of the text that is kept. Delimiters without content behind them are cut off.
    private var end: Int
    private var delimiters: [Delimiter] = []
    private var brackets: [Bracket] = []
    /// The offsets of characters that are not shown.
    private var removed: [Int] = []
    private var closingBackticks: [UInt8] = []

    // MARK: - Initializers
    init(_ text: ArraySlice<UInt8>, findsFormulas: Bool, findsTags: Bool) {
        self.text = text
        self.findsFormulas = findsFormulas
        self.findsTags = findsTags
        self.end = text.endIndex
    }

    // MARK: - Methods
    /// Returns the text with everything closed, or `nil` if there is nothing to close.
    mutating func close() -> [UInt8]? {
        end = endWithoutSpaces(before: end)
        let trimmedEnd = end
        findOpenMarkup()
        removeOpenBrackets()
        removeDelimitersWithoutContent()

        let suffix = closingBackticks + delimiters.reversed().flatMap(\.closing)
        guard end != trimmedEnd || !suffix.isEmpty || !removed.isEmpty else { return nil }
        return text.indices.prefix { $0 < end }.filter { !removed.contains($0) }.map { text[$0] } + suffix
    }

    private mutating func findOpenMarkup() {
        var position = text.startIndex
        while position < end {
            switch text[position] {
            case UInt8(ascii: "\\"):
                if position + 1 == text.endIndex {
                    // The escaped character is still missing.
                    end = position
                }
                position += 2
            case UInt8(ascii: "`"):
                guard let next = endOfCode(at: position) else { return }
                position = next
            case UInt8(ascii: "*"), UInt8(ascii: "_"), UInt8(ascii: "~"):
                position = readDelimiter(at: position)
            case UInt8(ascii: "<"):
                position = readTag(at: position)
            case UInt8(ascii: "!") where position + 1 == text.endIndex,
                 UInt8(ascii: "$") where position + 1 == text.endIndex && findsFormulas:
                // Probably the beginning of an image or formula, unless it belongs to the word before it.
                if kind(ofCharacterBefore: position) != .other {
                    end = position
                }
                position += 1
            case UInt8(ascii: "!") where position + 1 < end && text[position + 1] == UInt8(ascii: "["):
                brackets.append(Bracket(position: position, isImage: true, delimiterCount: delimiters.count))
                position += 2
            case UInt8(ascii: "["):
                brackets.append(Bracket(position: position, isImage: false, delimiterCount: delimiters.count))
                position += 1
            case UInt8(ascii: "]"):
                guard let next = endOfLink(at: position) else { return }
                position = next
            default:
                position += 1
            }
        }
    }

    // MARK: Code
    /// Returns the end of a code span, or closes it and returns `nil`.
    private mutating func endOfCode(at start: Int) -> Int? {
        let count = count(of: UInt8(ascii: "`"), from: start)
        var position = start + count
        var lastCount = 0
        while position < end {
            guard text[position] == UInt8(ascii: "`") else {
                lastCount = 0
                position += 1
                continue
            }
            lastCount = self.count(of: UInt8(ascii: "`"), from: position)
            position += lastCount
            if lastCount == count { return position }
        }
        if end == start + count {
            end = start
        } else {
            // Some of the closing backticks may be there already. If there are too many, they are part of the code.
            closingBackticks = Array(repeating: UInt8(ascii: "`"), count: lastCount > count ? count : count - lastCount)
            if lastCount > count {
                closingBackticks.insert(UInt8(ascii: " "), at: 0)
            }
        }
        return nil
    }

    // MARK: Emphasis
    private mutating func readDelimiter(at position: Int) -> Int {
        let character = text[position]
        let count = count(of: character, from: position)
        let next = position + count
        let isLast = next == text.endIndex
        guard character != UInt8(ascii: "~") || count == 2 || (count == 1 && isLast) else { return next }

        let before = kind(ofCharacterBefore: position)
        let after = kind(ofCharacterAt: next)
        let isLeftFlanking = after != .space && (after != .punctuation || before != .other)
        let isRightFlanking = before != .space && (before != .punctuation || after != .other)
        let isUnderscore = character == UInt8(ascii: "_")
        let canOpen = isLeftFlanking && (!isUnderscore || !isRightFlanking || before == .punctuation)
        let canClose = isRightFlanking && (!isUnderscore || !isLeftFlanking || after == .punctuation)

        var delimiter = Delimiter(character: character, position: position, length: count, canClose: canClose, remaining: count)
        if canClose {
            closeDelimiters(with: &delimiter, canOpen: canOpen)
        }
        if canOpen, !delimiter.isMatched {
            delimiters.append(delimiter)
        } else if isLast {
            // More characters of this delimiter may follow, so it is not clear yet what it means.
            end = next - delimiter.remaining
        }
        return next
    }

    private mutating func closeDelimiters(with closing: inout Delimiter, canOpen: Bool) {
        while !closing.isMatched {
            let index = delimiters.suffix(Self.maximumDepth).lastIndex { opening in
                guard opening.character == closing.character else { return false }
                let total = opening.length + closing.length
                return closing.character == UInt8(ascii: "~") || !(opening.canClose || canOpen) || !total.isMultiple(of: 3)
                    || (opening.length.isMultiple(of: 3) && closing.length.isMultiple(of: 3))
            }
            guard let index else { return }
            let count = min(2, delimiters[index].remaining, closing.remaining)
            closing.remaining -= count
            delimiters[index].remaining -= count
            delimiters.removeSubrange((delimiters[index].isMatched ? index : index + 1)...)
        }
    }

    private mutating func removeDelimitersWithoutContent() {
        end = endWithoutSpaces(before: end)
        while closingBackticks.isEmpty, let last = delimiters.last, last.position + last.length >= end {
            delimiters.removeLast()
            end = endWithoutSpaces(before: min(end, last.position))
        }
    }

    // MARK: Links and images
    /// Returns the position behind a closing bracket and its destination, or `nil` if the destination is incomplete.
    private mutating func endOfLink(at position: Int) -> Int? {
        let next = position + 1
        guard let bracket = brackets.popLast(), !isFootnote(bracket) else { return next }

        let isIncomplete: Bool
        var linkEnd = next
        if next == text.endIndex {
            isIncomplete = true
        } else if text[next] == UInt8(ascii: "(") {
            switch Destination(text[(next + 1)...]) {
            case let .complete(end):
                linkEnd = end
                isIncomplete = false
            case .incomplete:
                isIncomplete = true
            case .invalid:
                return next
            }
        } else if text[next] == UInt8(ascii: "[") {
            let labelEnd = text[next...].firstIndex(of: UInt8(ascii: "]"))
            isIncomplete = labelEnd == nil
            linkEnd = labelEnd.map { $0 + 1 } ?? next
        } else {
            return next
        }

        guard isIncomplete else {
            delimiters.removeSubrange(min(bracket.delimiterCount, delimiters.count)...)
            return linkEnd
        }
        end = position
        brackets.append(bracket)
        return nil
    }

    private mutating func removeOpenBrackets() {
        if let image = brackets.first(where: \.isImage) {
            end = image.position
            closingBackticks = []
            delimiters.removeAll { $0.position > end }
        }
        let isCheckbox = text.first == UInt8(ascii: "[") && text.count <= 3
        for bracket in brackets where bracket.position < end && !isFootnote(bracket) {
            if isCheckbox {
                end = bracket.position
            } else if end - bracket.position <= Self.maximumLinkTextLength {
                removed.append(bracket.position)
            }
        }
        if let first = removed.first, removed.count == end - first {
            end = first
        }
    }

    private func isFootnote(_ bracket: Bracket) -> Bool {
        !bracket.isImage && bracket.position + 1 < text.endIndex && text[bracket.position + 1] == UInt8(ascii: "^")
    }

    // MARK: Tags
    private mutating func readTag(at position: Int) -> Int {
        guard let next = endOfTag(at: position) else {
            if findsTags, InlineTag.isBeginning(text[position ..< end]) {
                end = position
            }
            return position + 1
        }
        switch findsTags ? InlineTag(text[position ..< next]) : nil {
        case let .opening(_, name):
            delimiters.append(Delimiter(
                character: text[position],
                position: position,
                length: next - position,
                canClose: false,
                remaining: 1,
                tagName: name,
            ))
        case let .closing(_, name):
            if let index = delimiters.suffix(Self.maximumDepth).lastIndex(where: { $0.tagName == name }) {
                delimiters.removeSubrange(index...)
            }
        case .lineBreak, nil:
            break
        }
        return next
    }

    private func endOfTag(at position: Int) -> Int? {
        guard position + 1 < end, text[position + 1] > UInt8(ascii: " "),
              let tagEnd = text[(position + 1) ..< end].firstIndex(where: { $0 == UInt8(ascii: ">") || $0 == UInt8(ascii: "<") }),
              text[tagEnd] == UInt8(ascii: ">")
        else { return nil }
        return tagEnd + 1
    }

    // MARK: Characters
    private func count(of character: UInt8, from start: Int) -> Int {
        text[start...].prefix { $0 == character }.count
    }

    private func endWithoutSpaces(before end: Int) -> Int {
        text[..<end].lastIndex { !isSpace($0) }.map { $0 + 1 } ?? text.startIndex
    }

    private func isSpace(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: " ") || (0x09 ... 0x0D).contains(byte)
    }

    private func kind(ofCharacterBefore position: Int) -> CharacterKind {
        let lead = text[..<position].lastIndex { $0 & 0b1100_0000 != 0b1000_0000 }
        return lead.map { kind(of: text[$0 ..< position]) } ?? .space
    }

    private func kind(ofCharacterAt position: Int) -> CharacterKind {
        kind(of: text[position...].prefix(4))
    }

    private func kind(of bytes: ArraySlice<UInt8>) -> CharacterKind {
        guard let scalar = String(decoding: bytes, as: UTF8.self).unicodeScalars.first else { return .space }
        if scalar.properties.isWhitespace { return .space }
        if scalar.isASCII {
            return (0x21 ... 0x2F).contains(scalar.value) || (0x3A ... 0x40).contains(scalar.value)
                || (0x5B ... 0x60).contains(scalar.value) || (0x7B ... 0x7E).contains(scalar.value) ? .punctuation : .other
        }
        switch scalar.properties.generalCategory {
        case .connectorPunctuation, .dashPunctuation, .openPunctuation, .closePunctuation, .initialPunctuation, .finalPunctuation,
             .otherPunctuation: return .punctuation
        default: return .other
        }
    }
}

/// The part of a link between parentheses, of which the end may be missing.
private enum Destination {
    /// The associated value is the offset behind the closing parenthesis.
    case complete(Int)
    case incomplete
    case invalid

    /// - Parameter text: The text behind the opening parenthesis.
    init(_ text: ArraySlice<UInt8>) {
        let isSpace: (UInt8) -> Bool = { $0 == UInt8(ascii: " ") || (0x09 ... 0x0D).contains($0) }
        var rest = text.drop(while: isSpace)

        if rest.first == UInt8(ascii: "<") {
            // A destination in angle brackets, which can contain spaces.
            let end = rest.dropFirst().firstIndex { "<>\n".utf8.contains($0) }
            guard let end, rest[end] == UInt8(ascii: ">") else {
                self = end == nil ? .incomplete : .invalid
                return
            }
            rest = rest[(end + 1)...]
        } else {
            // Any other destination ends at a space, or at the parenthesis that closes the link.
            var depth = 0
            var position = rest.startIndex
            while position < rest.endIndex, !isSpace(rest[position]) {
                if rest[position] == UInt8(ascii: "\\") {
                    position += 1
                } else if rest[position] == UInt8(ascii: "(") {
                    depth += 1
                } else if rest[position] == UInt8(ascii: ")") {
                    if depth == 0 { break }
                    depth -= 1
                }
                position += 1
            }
            rest = rest[min(position, rest.endIndex)...]
        }

        rest = rest.drop(while: isSpace)
        if let quote = rest.first, "\"'(".utf8.contains(quote) {
            // The title in quotes or parentheses.
            let closingQuote = quote == UInt8(ascii: "(") ? UInt8(ascii: ")") : quote
            guard let end = rest.dropFirst().firstIndex(of: closingQuote) else {
                self = .incomplete
                return
            }
            rest = rest[(end + 1)...].drop(while: isSpace)
        }
        switch rest.first {
        case nil: self = .incomplete
        case UInt8(ascii: ")"): self = .complete(rest.startIndex + 1)
        default: self = .invalid
        }
    }
}
