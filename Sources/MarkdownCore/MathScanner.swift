/// Finds formulas in a source before cmark reads it.
///
/// Recognized are `$…$`, `$$…$$`, `\(…\)` and `\[…\]` outside of code, URLs and link definitions.
/// Similar to Pandoc, `$` only opens a formula in front of a character that is not a space, and only closes one behind such a
/// character and in front of anything but a digit. Text such as "$5 and $10" is therefore left alone.
///
/// The scanner reads line by line and never looks back, so it finds the same formulas if it starts at a later
/// ``Result/independentLines`` entry.
struct MathScanner {
    struct Result {
        /// The source with all formulas hidden by ``SourceMask``, or `nil` if there are none.
        var masked: [UInt8]?
        /// The offsets of the lines that can be read without knowing what comes before them.
        var independentLines: [Int] = []
        /// The first delimiter that may get another meaning once more text is appended.
        var firstUndecided = Int.max

        /// How the source ends, which is where streamed text continues.
        var context: LineContext
        /// The beginning of the paragraph or heading that has not ended yet.
        var paragraphStart: Int?
        /// The formulas that may still be closed by the text that follows.
        var openFormulas: [OpenFormula] = []
        /// Whether the last line may still turn from the underline of a heading into something else.
        var endsWithUnderline = false
    }

    struct OpenFormula {
        let start: Int
        let delimiter: SourceMask.Delimiter
        let prefixes: [Range<Int>]
        let paragraphStart: Int
        let isAtStartOfLine: Bool
    }

    private struct Match {
        /// The offset of the closing delimiter.
        var closing: Int?
        /// Whether appending text could change the outcome.
        var isUndecided = false
        /// Whether the formula could still be closed.
        var isOpen = false
        var prefixes: [Range<Int>] = []
    }

    // MARK: - Public Properties
    /// The number of bytes after which an opening delimiter without a counterpart is treated as text.
    ///
    /// Without a limit, a single `$$` would keep the whole rest of a streamed document undecided.
    static let maximumFormulaLength = 16 * 1024

    // MARK: - Private Properties
    private let source: UnsafeBufferPointer<UInt8>
    private let findsFormulas: Bool
    private var result: Result

    /// For every length of a backtick run, the offset before which no such run follows.
    private var backticksSearchedUpTo = Array(repeating: 0, count: maximumBacktickCount + 1)

    /// cmark does not recognize code spans with longer delimiters.
    private static let maximumBacktickCount = 80

    // MARK: - Initializers
    private init(_ source: UnsafeBufferPointer<UInt8>, options: MarkdownParsingOptions) {
        self.source = source
        self.findsFormulas = options.parsesMath
        self.result = Result(context: LineContext(recognizesFootnotes: options.parsesFootnotes))
    }

    // MARK: - Methods
    static func scan(_ source: UnsafeBufferPointer<UInt8>, options: MarkdownParsingOptions) -> Result {
        var scanner = MathScanner(source, options: options)
        var position = 0
        while position < source.count {
            position = scanner.scanLine(at: position)
        }
        return scanner.result
    }

    /// A quick check that avoids scanning most sources.
    static func mayContainFormulas(_ source: UnsafeBufferPointer<UInt8>) -> Bool {
        for index in source.indices {
            switch source[index] {
            case UInt8(ascii: "$"):
                return true
            case UInt8(ascii: "\\") where index + 1 < source.count:
                if source[index + 1] == UInt8(ascii: "(") || source[index + 1] == UInt8(ascii: "[") { return true }
            default:
                break
            }
        }
        return false
    }

    // MARK: Lines
    private mutating func scanLine(at start: Int) -> Int {
        let end = lineEnd(from: start)
        let line = result.context.read(LineCursor(source, line: start ..< end))
        if line.isIndependent {
            result.independentLines.append(start)
        }
        result.endsWithUnderline = line.content == .marker && line.continuesParagraph && end == source.count

        switch line.content {
        case .paragraph where !line.continuesParagraph:
            result.paragraphStart = line.start
        case .heading:
            result.paragraphStart = end == source.count ? line.start : nil
        case .paragraph:
            break
        case .blank, .code, .marker:
            if !result.endsWithUnderline {
                result.paragraphStart = nil
            }
            return lineStart(after: end)
        }
        guard findsFormulas, !isLinkDefinition(start: line.start, end: end) else { return lineStart(after: end) }
        return scanText(of: line, end: end)
    }

    /// Scans the text of a line, and the following ones if a formula or code span extends into them.
    private mutating func scanText(of line: LineContext.Line, end: Int) -> Int {
        // A table cell always ends with its line.
        let spansLines = line.content == .paragraph && byte(at: line.start) != UInt8(ascii: "|")
        var position = line.start
        var end = end

        func isFollowed(by characters: StaticString) -> Bool {
            guard position + characters.utf8CodeUnitCount < end else { return false }
            return UnsafeBufferPointer(start: characters.utf8Start, count: characters.utf8CodeUnitCount)
                .elementsEqual(source[position + 1 ... position + characters.utf8CodeUnitCount])
        }

        while position < end {
            var delimiter: SourceMask.Delimiter?
            var length = 1
            switch source[position] {
            case UInt8(ascii: "\\"):
                length = 2
                delimiter = isFollowed(by: "(") ? .parenthesis : isFollowed(by: "[") ? .bracket : nil
            case UInt8(ascii: "$"):
                length = count(of: UInt8(ascii: "$"), from: position)
                delimiter = length == 1 ? .dollar : length == 2 ? .doubleDollar : nil
            case UInt8(ascii: "`"):
                length = count(of: UInt8(ascii: "`"), from: position)
                if let closing = endOfCode(from: position, count: length, lineEnd: end, spansLines: spansLines) {
                    position = closing
                    end = closing <= end ? end : lineEnd(from: closing)
                    continue
                }
            case UInt8(ascii: "]") where isFollowed(by: "("):
                position = endOfDestination(from: position + 2, lineEnd: end)
                continue
            case UInt8(ascii: ":") where isFollowed(by: "//"):
                position = endOfURL(from: position + 3, lineEnd: end)
                continue
            default:
                break
            }

            if let delimiter, let closing = endOfFormula(
                delimiter,
                at: position,
                line: line,
                lineEnd: end,
                spansLines: spansLines,
            ) {
                position = closing
                end = closing <= end ? end : lineEnd(from: closing)
            } else {
                position += length
            }
        }
        return lineStart(after: end)
    }

    // MARK: Formulas
    /// Hides the formula that starts at the given offset and returns where it ends.
    private mutating func endOfFormula(
        _ delimiter: SourceMask.Delimiter,
        at start: Int,
        line: LineContext.Line,
        lineEnd: Int,
        spansLines: Bool,
    ) -> Int? {
        let contentStart = start + delimiter.length
        if delimiter == .dollar {
            guard contentStart < lineEnd, !isSpace(source[contentStart]), start == 0 || !isAlphanumeric(source[start - 1]) else {
                return nil
            }
        }
        let match = closing(of: delimiter, from: contentStart, line: line, lineEnd: lineEnd, spansLines: spansLines)
        if match.isUndecided {
            result.firstUndecided = min(result.firstUndecided, start)
        }
        if match.isOpen {
            result.openFormulas.append(OpenFormula(
                start: start,
                delimiter: delimiter,
                prefixes: match.prefixes,
                paragraphStart: result.paragraphStart ?? line.start,
                isAtStartOfLine: start == line.start,
            ))
        }
        guard let closing = match.closing, !source[contentStart ..< closing].allSatisfy(isSpace) else { return nil }

        let end = closing + delimiter.length
        var masked = result.masked ?? Array(source)
        result.masked = nil
        SourceMask.maskFormula(start ..< end, delimiter, prefixes: match.prefixes, in: &masked)
        result.masked = masked
        return end
    }

    private func closing(
        of delimiter: SourceMask.Delimiter,
        from start: Int,
        line: LineContext.Line,
        lineEnd end: Int,
        spansLines: Bool,
    ) -> Match {
        var match = Match()
        var end = end
        var position = start
        var lineStart = start
        var followsBlankLine = false

        while true {
            match.isUndecided = end == source.count
            while position < end {
                // A formula never contains another one, and backticks are far more likely to be code than LaTeX.
                guard position - start < Self.maximumFormulaLength, source[position] != UInt8(ascii: "`") else { return match }
                if source[position] == UInt8(ascii: "\\") {
                    switch (delimiter, byte(at: position + 1)) {
                    case (.parenthesis, UInt8(ascii: ")")), (.bracket, UInt8(ascii: "]")):
                        match.closing = position
                        return match
                    case (.parenthesis, UInt8(ascii: "(")), (.bracket, UInt8(ascii: "[")):
                        return match
                    default:
                        position = min(position + 2, end)
                    }
                } else if source[position] == UInt8(ascii: "$"), delimiter == .dollar {
                    let isClosing = position > lineStart && !isSpace(source[position - 1]) && !isDigit(at: position + 1)
                    match.closing = isClosing ? position : nil
                    return match
                } else if source[position] == UInt8(ascii: "$"), delimiter == .doubleDollar {
                    let count = count(of: UInt8(ascii: "$"), from: position)
                    if count == 2 {
                        match.closing = position
                        return match
                    }
                    position += count
                } else {
                    position += 1
                }
            }

            let next = self.lineStart(after: end)
            guard next < source.count, spansLines else {
                match.isOpen = next == source.count && (spansLines || end == source.count)
                match.isUndecided = match.isOpen
                return match
            }
            end = lineEnd(from: next)
            match.isUndecided = end == source.count
            let cursor = LineCursor(source, line: next ..< end)
            if delimiter.isDisplay {
                guard let continuation = result.context.formulaContinuation(
                    cursor,
                    depth: line.depth,
                    followsBlankLine: followsBlankLine,
                ) else { return match }
                position = continuation.start
                followsBlankLine = followsBlankLine || continuation.isBlank
            } else {
                guard let continuation = result.context.paragraphContinuation(cursor) else { return match }
                position = continuation
            }
            match.prefixes.append(next ..< position)
            lineStart = position
        }
    }

    // MARK: Text without formulas
    /// Returns the offset behind the code span that is opened by a run of backticks.
    private mutating func endOfCode(from start: Int, count length: Int, lineEnd end: Int, spansLines: Bool) -> Int? {
        guard length <= Self.maximumBacktickCount, start >= backticksSearchedUpTo[length] else { return nil }
        var position = start + length
        var end = end
        while true {
            while position < end {
                guard source[position] == UInt8(ascii: "`") else {
                    position += 1
                    continue
                }
                let count = count(of: UInt8(ascii: "`"), from: position)
                position += count
                if count == length {
                    if end == source.count {
                        result.firstUndecided = min(result.firstUndecided, start)
                    }
                    return position
                }
            }
            let next = lineStart(after: end)
            let nextEnd = next < source.count ? lineEnd(from: next) : next
            if nextEnd == source.count {
                result.firstUndecided = min(result.firstUndecided, start)
            }
            guard next < source.count, spansLines,
                  let continuation = result.context.paragraphContinuation(LineCursor(source, line: next ..< nextEnd))
            else {
                backticksSearchedUpTo[length] = end
                return nil
            }
            position = continuation
            end = nextEnd
        }
    }

    private func endOfDestination(from start: Int, lineEnd: Int) -> Int {
        var depth = 0
        for position in start ..< lineEnd {
            switch source[position] {
            case UInt8(ascii: "("):
                depth += 1
            case UInt8(ascii: ")"):
                if depth == 0 { return position + 1 }
                depth -= 1
            case UInt8(ascii: " "), UInt8(ascii: "\t"):
                return position
            default:
                break
            }
        }
        return lineEnd
    }

    private func endOfURL(from start: Int, lineEnd: Int) -> Int {
        source[start ..< lineEnd].firstIndex { isSpace($0) || "<>|)".utf8.contains($0) } ?? lineEnd
    }

    /// Whether the line looks like `[label]: destination`.
    private func isLinkDefinition(start: Int, end: Int) -> Bool {
        guard byte(at: start) == UInt8(ascii: "["), byte(at: start + 1) != UInt8(ascii: "^"),
              let bracket = source[start + 1 ..< end].firstIndex(where: { $0 == UInt8(ascii: "[") || $0 == UInt8(ascii: "]") })
        else { return false }
        return source[bracket] == UInt8(ascii: "]") && byte(at: bracket + 1) == UInt8(ascii: ":")
    }

    // MARK: Characters
    private func byte(at offset: Int) -> UInt8? {
        offset < source.count ? source[offset] : nil
    }

    private func lineEnd(from start: Int) -> Int {
        var end = start
        while end < source.count, source[end] != UInt8(ascii: "\n"), source[end] != UInt8(ascii: "\r") {
            end += 1
        }
        return end
    }

    private func lineStart(after end: Int) -> Int {
        guard end < source.count else { return end }
        return byte(at: end) == UInt8(ascii: "\r") && byte(at: end + 1) == UInt8(ascii: "\n") ? end + 2 : end + 1
    }

    private func count(of character: UInt8, from start: Int) -> Int {
        source[start...].prefix { $0 == character }.count
    }

    private func isSpace(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: " ") || (0x09 ... 0x0D).contains(byte)
    }

    private func isDigit(at offset: Int) -> Bool {
        byte(at: offset).map { (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains($0) } ?? false
    }

    private func isAlphanumeric(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "0") ... UInt8(ascii: "9"), UInt8(ascii: "A") ... UInt8(ascii: "Z"),
             UInt8(ascii: "a") ... UInt8(ascii: "z"):
            true
        default:
            false
        }
    }
}
