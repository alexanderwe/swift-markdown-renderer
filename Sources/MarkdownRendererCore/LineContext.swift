/// Follows the lists, quotes and code blocks of a source line by line.
///
/// This is a small part of the block structure rules of CommonMark: just enough to know which lines contain text, and which
/// characters at the beginning of a line belong to a list or a quote.
struct LineContext {
    private enum Container {
        case quote
        /// `width` is the number of columns by which following lines have to be indented.
        case item(width: Int)
    }

    private struct Fence {
        let character: UInt8
        let length: Int
    }

    enum Content: Equatable {
        case blank
        case code
        case heading
        case paragraph
        /// A line without text, such as a thematic break or the underline of a heading.
        case marker
    }

    /// What a line consists of.
    struct Line {
        let content: Content
        /// Where the line begins behind the characters that belong to lists and quotes, and behind its indentation.
        let start: Int
        /// Whether the line has the same meaning if everything before it is missing.
        let isIndependent: Bool
        /// Whether the line belongs to the paragraph of the previous line.
        let continuesParagraph: Bool
        /// The number of surrounding lists and quotes this line is properly indented for.
        let depth: Int
    }

    // MARK: - Public Properties
    let recognizesFootnotes: Bool
    private(set) var isInParagraph = false

    /// The character of the fence around the current line, or `nil` outside of fenced code.
    var fenceCharacter: UInt8? { fence?.character }

    // MARK: - Private Properties
    private var containers: [Container] = []
    private var fence: Fence?

    // MARK: - Initializers
    init(recognizesFootnotes: Bool) {
        self.recognizesFootnotes = recognizesFootnotes
    }

    // MARK: - Methods
    /// Reads the next line and updates the context.
    mutating func read(_ cursor: LineCursor) -> Line {
        var cursor = cursor
        let matched = skipContainers(&cursor)
        let wasInParagraph = isInParagraph
        let wasInFence = fence != nil

        func line(_ content: Content, isIndependent: Bool = false, continuesParagraph: Bool = false, depth: Int) -> Line {
            Line(
                content: content,
                start: cursor.contentStart,
                isIndependent: isIndependent,
                continuesParagraph: continuesParagraph,
                depth: depth,
            )
        }

        if let fence, matched == containers.count {
            if cursor.closesFence(character: fence.character, length: fence.length) {
                self.fence = nil
            }
            return line(.code, depth: matched)
        }
        fence = nil

        if wasInParagraph, matched == containers.count, cursor.isUnderline {
            isInParagraph = false
            return line(.marker, continuesParagraph: true, depth: matched)
        }
        if wasInParagraph, !cursor.isBlank, !cursor.startsBlock(recognizesFootnotes: recognizesFootnotes) {
            // A paragraph continues even without the indentation or the `>` of its list or quote.
            return line(.paragraph, continuesParagraph: true, depth: matched)
        }

        containers.removeLast(containers.count - matched)
        isInParagraph = false
        let isIndependent = matched == 0 && !wasInFence
        while let container = openContainer(&cursor) {
            containers.append(container)
        }

        let content: Content
        if cursor.isBlank {
            content = .blank
        } else if cursor.indentation >= 4 {
            content = .code
        } else if let opening = cursor.fenceOpening {
            fence = Fence(character: opening.character, length: opening.length)
            content = .code
        } else if cursor.isHeading {
            content = .heading
        } else if cursor.isThematicBreak {
            content = .marker
        } else {
            isInParagraph = true
            content = .paragraph
        }
        return line(content, isIndependent: isIndependent, depth: containers.count)
    }

    /// Returns where the text of a paragraph continues on the given line, or `nil` if the paragraph ends before it.
    func paragraphContinuation(_ cursor: LineCursor) -> Int? {
        var cursor = cursor
        _ = skipContainers(&cursor)
        guard !cursor.isBlank, !cursor.startsBlock(recognizesFootnotes: recognizesFootnotes), !cursor.isUnderline else {
            return nil
        }
        return cursor.contentStart
    }

    /// Returns where a formula that stands on its own continues on the given line, or `nil` if it cannot continue.
    ///
    /// - Parameters:
    ///   - depth: The ``Line/depth`` of the line that opened the formula.
    ///   - followsBlankLine: Whether there was a blank line since the formula was opened.
    func formulaContinuation(_ cursor: LineCursor, depth: Int, followsBlankLine: Bool) -> (start: Int, isBlank: Bool)? {
        var cursor = cursor
        let matched = skipContainers(&cursor, limit: depth)
        if matched < depth, cursor.isBlank || followsBlankLine || cursor.startsBlock(recognizesFootnotes: recognizesFootnotes) {
            return nil
        }
        // LaTeX lines never look like this, so the opening delimiter was meant as text.
        guard !cursor.isHeading, cursor.fenceOpening == nil else { return nil }
        return (cursor.contentStart, cursor.isBlank)
    }

    /// Skips the prefixes of the surrounding lists and quotes and returns how many of them the line continues.
    private func skipContainers(_ cursor: inout LineCursor, limit: Int = .max) -> Int {
        for (index, container) in containers.prefix(limit).enumerated() {
            switch container {
            case .quote:
                guard cursor.skipQuoteMarker() else { return index }
            case let .item(width):
                if cursor.isBlank { continue }
                guard cursor.indentation >= width else { return index }
                cursor.skipColumns(width)
            }
        }
        return min(limit, containers.count)
    }

    private func openContainer(_ cursor: inout LineCursor) -> Container? {
        if cursor.skipQuoteMarker() {
            return .quote
        }
        if recognizesFootnotes, cursor.skipFootnoteMarker() {
            return .item(width: 4)
        }
        return cursor.skipListMarker().map { .item(width: $0) }
    }
}

/// Reads the characters at the beginning of a line that decide about its meaning.
struct LineCursor {
    // MARK: - Public Properties
    /// The number of columns before the content.
    private(set) var indentation = 0
    /// The offset of the first character that is not a space or tab.
    private(set) var contentStart: Int

    var isBlank: Bool { contentStart == end }

    var isHeading: Bool {
        guard indentation < 4 else { return false }
        let level = count(of: UInt8(ascii: "#"))
        return (1 ... 6).contains(level) && isSpaceOrEnd(at: level)
    }

    var isThematicBreak: Bool {
        guard indentation < 4, contentStart >= thematicBreakStart else { return false }
        return source[contentStart ..< end].count { $0 == source[contentStart] } >= 3
    }

    /// Whether the line turns the paragraph before it into a heading.
    var isUnderline: Bool {
        guard indentation < 4, let first = byte(at: 0), first == UInt8(ascii: "=") || first == UInt8(ascii: "-") else {
            return false
        }
        return source[contentStart + count(of: first) ..< end].allSatisfy { $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t") }
    }

    var fenceOpening: (character: UInt8, length: Int)? {
        guard indentation < 4, let first = byte(at: 0), first == UInt8(ascii: "`") || first == UInt8(ascii: "~") else {
            return nil
        }
        let length = count(of: first)
        guard length >= 3 else { return nil }
        if first == UInt8(ascii: "`"), source[contentStart + length ..< end].contains(first) {
            return nil
        }
        return (first, length)
    }

    // MARK: - Private Properties
    private let source: UnsafeBufferPointer<UInt8>
    /// The offset behind the line, without its line ending.
    private let end: Int
    private var position: Int
    /// The column of `position`. It differs from the offset if the line contains tabs.
    private var column = 0
    /// The columns of a tab that remain after a part of it was skipped.
    private var remainingColumns = 0
    private let thematicBreakStart: Int

    private var listMarkerLength: Int? {
        guard indentation < 4, let first = byte(at: 0), !isThematicBreak else { return nil }
        var length = 1
        if isDigit(first) {
            while length < 9, let next = byte(at: length), isDigit(next) {
                length += 1
            }
            guard byte(at: length) == UInt8(ascii: ".") || byte(at: length) == UInt8(ascii: ")") else { return nil }
            length += 1
        } else if first != UInt8(ascii: "-"), first != UInt8(ascii: "*"), first != UInt8(ascii: "+") {
            return nil
        }
        return isSpaceOrEnd(at: length) ? length : nil
    }

    private var footnoteMarkerLength: Int? {
        guard indentation < 4, byte(at: 0) == UInt8(ascii: "["), byte(at: 1) == UInt8(ascii: "^") else { return nil }
        var length = 2
        while let next = byte(at: length), next != UInt8(ascii: "]") {
            guard next != UInt8(ascii: " "), next != UInt8(ascii: "\t") else { return nil }
            length += 1
        }
        guard length > 2, byte(at: length + 1) == UInt8(ascii: ":") else { return nil }
        return length + 2
    }

    // MARK: - Initializers
    init(_ source: UnsafeBufferPointer<UInt8>, line: Range<Int>) {
        self.source = source
        self.position = line.lowerBound
        self.contentStart = line.lowerBound
        self.end = line.upperBound
        self.thematicBreakStart = Self.thematicBreakStart(source, line)
        measureIndentation()
    }

    // MARK: - Methods
    private mutating func measureIndentation() {
        var contentColumn = column
        contentStart = position
        while contentStart < end, let width = width(ofSpaceAt: contentStart, column: contentColumn) {
            contentColumn += width
            contentStart += 1
        }
        indentation = remainingColumns + contentColumn - column
    }

    mutating func skipColumns(_ count: Int) {
        var skipped = remainingColumns
        while skipped < count, position < contentStart, let width = width(ofSpaceAt: position, column: column) {
            skipped += width
            column += width
            position += 1
        }
        remainingColumns = max(0, skipped - count)
        measureIndentation()
    }

    /// Skips the indentation and a marker behind it.
    private mutating func skipMarker(length: Int) {
        column += indentation - remainingColumns + length
        position = contentStart + length
        remainingColumns = 0
        measureIndentation()
    }

    private func width(ofSpaceAt offset: Int, column: Int) -> Int? {
        switch source[offset] {
        case UInt8(ascii: " "): 1
        case UInt8(ascii: "\t"): 4 - column % 4
        default: nil
        }
    }

    // MARK: Containers
    mutating func skipQuoteMarker() -> Bool {
        guard indentation < 4, byte(at: 0) == UInt8(ascii: ">") else { return false }
        skipMarker(length: 1)
        if indentation > 0 {
            skipColumns(1)
        }
        return true
    }

    /// Skips the marker of a list item and returns the columns by which its content is indented.
    mutating func skipListMarker() -> Int? {
        guard let length = listMarkerLength else { return nil }
        let outerIndentation = indentation
        skipMarker(length: length)
        // More than four columns belong to a code block that starts in the same line.
        let padding = isBlank || indentation > 4 ? 1 : indentation
        skipColumns(padding)
        return outerIndentation + length + padding
    }

    mutating func skipFootnoteMarker() -> Bool {
        guard let length = footnoteMarkerLength else { return false }
        skipMarker(length: length)
        return true
    }

    // MARK: Blocks
    /// Whether the line begins a block that interrupts a paragraph.
    func startsBlock(recognizesFootnotes: Bool) -> Bool {
        guard indentation < 4, !isBlank else { return false }
        return byte(at: 0) == UInt8(ascii: ">") || isHeading || isThematicBreak || fenceOpening != nil
            || listMarkerLength != nil || (recognizesFootnotes && footnoteMarkerLength != nil)
    }

    /// Returns the offset behind which the line only consists of spaces and one of the characters of a thematic break.
    ///
    /// Checking this once per line is necessary for a line with many list markers, because each of them could begin a break.
    private static func thematicBreakStart(_ source: UnsafeBufferPointer<UInt8>, _ line: Range<Int>) -> Int {
        var character: UInt8?
        var start = line.upperBound
        while start > line.lowerBound {
            let byte = source[start - 1]
            if byte != UInt8(ascii: " "), byte != UInt8(ascii: "\t") {
                guard "*-_".utf8.contains(byte), byte == character ?? byte else { break }
                character = byte
            }
            start -= 1
        }
        return start
    }

    func closesFence(character: UInt8, length: Int) -> Bool {
        guard indentation < 4, count(of: character) >= length else { return false }
        return source[contentStart + count(of: character) ..< end].allSatisfy {
            $0 == UInt8(ascii: " ") || $0 == UInt8(ascii: "\t")
        }
    }

    // MARK: Characters
    private func byte(at offset: Int) -> UInt8? {
        contentStart + offset < end ? source[contentStart + offset] : nil
    }

    private func isDigit(_ byte: UInt8) -> Bool {
        (UInt8(ascii: "0") ... UInt8(ascii: "9")).contains(byte)
    }

    private func isSpaceOrEnd(at offset: Int) -> Bool {
        guard let byte = byte(at: offset) else { return true }
        return byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t")
    }

    private func count(of character: UInt8) -> Int {
        source[contentStart ..< end].prefix { $0 == character }.count
    }
}
