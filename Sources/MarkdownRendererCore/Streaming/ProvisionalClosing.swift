import Foundation

/// Closes the markup at the end of a source that is still being received.
///
/// Without this step, `**bold` would first appear with its asterisks and jump once the closing ones arrive. It only changes a
/// copy of the text behind the finished blocks and never affects ``MarkdownIncrementalParser/document``:
/// - Emphasis, code, strikethrough, formulas and the tags of ``InlineTag`` are closed.
/// - Delimiters without any text behind them, and characters that may be the first part of a delimiter, are removed.
/// - Links are shown as plain text and images are hidden until their destination is complete.
/// - A table row at the beginning of a table gets the line below it that makes it a table.
struct ProvisionalClosing {
    // MARK: - Private Properties
    /// The source with everything hidden that cmark must not interpret.
    private var bytes: [UInt8]
    private let scan: MathScanner.Result
    private let options: MarkdownParsingOptions

    private var lastLineStart: Int {
        bytes.lastIndex { $0 == UInt8(ascii: "\n") || $0 == UInt8(ascii: "\r") }.map { $0 + 1 } ?? 0
    }

    /// The offset of a list, heading or thematic break marker at the end that may still turn out to be something else.
    ///
    /// For example, `*` can become a list item, but also the beginning of `**bold**`.
    private var partialMarkerStart: Int? {
        var line = bytes[lastLineStart...].drop { " \t>".utf8.contains($0) }
        while let first = line.first {
            let digits = line.prefix { (0x30 ... 0x39).contains($0) }
            let rest: ArraySlice<UInt8>
            if !digits.isEmpty {
                rest = line[digits.endIndex...]
                guard digits.count < 10, let punctuation = rest.first, ".)".utf8.contains(punctuation) else { return nil }
            } else {
                guard "-*+_#".utf8.contains(first) else { return nil }
                rest = line
            }
            let end = first == UInt8(ascii: "#") ? rest.drop { $0 == first } : rest.dropFirst()
            if end.isEmpty || (end.elementsEqual([first]) && "-*_".utf8.contains(first)) {
                return line.startIndex
            }
            // Another marker may follow in the same line.
            guard end.first == UInt8(ascii: " "), !"_#".utf8.contains(first) else { return nil }
            line = end.drop { $0 == UInt8(ascii: " ") }
        }
        return nil
    }

    // MARK: - Methods
    /// Parses a source as if it were closed, or returns `nil` if there is nothing to close.
    static func parse(
        _ source: UnsafeBufferPointer<UInt8>,
        after context: FinishedContext,
        documentLength: Int,
        options: MarkdownParsingOptions,
    ) -> ParsedFragment? {
        guard let bytes = close(source, options: options) else { return nil }
        return bytes.withUnsafeBufferPointer {
            BlockParser.parse($0, after: context, documentLength: documentLength, options: options)
        }
    }

    static func close(_ source: UnsafeBufferPointer<UInt8>, options: MarkdownParsingOptions) -> [UInt8]? {
        let masked = SourceMask.mask(source) ?? Array(source)
        let scan = masked.withUnsafeBufferPointer { MathScanner.scan($0, options: options) }
        var closing = ProvisionalClosing(bytes: scan.masked ?? masked, scan: scan, options: options)
        let original = closing.bytes
        closing.close(masked)
        return closing.bytes == original ? nil : closing.bytes
    }

    private mutating func close(_ masked: [UInt8]) {
        if let formula = scan.openFormulas.first(where: { isLikelyFormula($0, in: masked) }) {
            bytes.replaceSubrange(formula.start..., with: masked[formula.start...])
            closeFormula(formula)
            closeText(from: formula.paragraphStart)
        } else if let character = scan.context.fenceCharacter {
            removePartialFence(character)
        } else if let marker = partialMarkerStart {
            bytes.removeSubrange(marker...)
        } else if let start = scan.paragraphStart {
            guard scan.context.isInParagraph || scan.endsWithUnderline else {
                return closeText(from: start)
            }
            guard !closeTable(from: start) else { return }
            if scan.endsWithUnderline {
                // This is more likely to become a list or a thematic break than a heading.
                bytes.removeSubrange(lastLineStart...)
            }
            closeText(from: start)
        }
    }

    private mutating func removePartialFence(_ character: UInt8) {
        let line = bytes[lastLineStart...].drop { " \t>".utf8.contains($0) }
        if !line.isEmpty, line.allSatisfy({ $0 == character }) {
            bytes.removeSubrange(lastLineStart...)
        }
    }

    // MARK: Formulas
    /// Whether an opening delimiter really belongs to a formula and not to a text such as "$5".
    private func isLikelyFormula(_ formula: MathScanner.OpenFormula, in bytes: [UInt8]) -> Bool {
        let content = bytes[(formula.start + formula.delimiter.length)...]
        switch formula.delimiter {
        case .dollar:
            // Numbers are more likely to be prices, and several words to be text with the name of a variable.
            guard let first = content.first, !(0x30 ... 0x39).contains(first) else { return false }
            return content.contains { "\\_^{}=+-*/<>|(".utf8.contains($0) } || !content.drop { !isSpace($0) }
                .contains { !isSpace($0) }
        case .parenthesis:
            return true
        case .doubleDollar, .bracket:
            return formula.isAtStartOfLine || !content.contains(UInt8(ascii: "\n"))
        }
    }

    private mutating func closeFormula(_ formula: MathScanner.OpenFormula) {
        // The first character of the closing delimiter may be there already.
        var end = bytes.count
        let backslashes = bytes[formula.start...].reversed().prefix { $0 == UInt8(ascii: "\\") }.count
        if bytes.last == UInt8(ascii: "$") || backslashes % 2 == 1 {
            end -= 1
        }
        let contentStart = formula.start + formula.delimiter.length
        guard end > contentStart, bytes[contentStart ..< end].contains(where: { !isSpace($0) }) else {
            bytes.removeSubrange(formula.start...)
            return
        }
        bytes.removeSubrange(end...)
        bytes.append(contentsOf: formula.delimiter.closing.utf8)
        let prefixes = formula.prefixes.map { $0.clamped(to: 0 ..< end) }
        SourceMask.maskFormula(formula.start ..< bytes.count, formula.delimiter, prefixes: prefixes, in: &bytes)
    }

    // MARK: Text
    private mutating func closeText(from start: Int) {
        guard start < bytes.count else { return }
        var closing = InlineClosing(bytes[start...], findsFormulas: options.parsesMath, findsTags: options.parsesInlineHTML)
        if let text = closing.close() {
            bytes.replaceSubrange(start..., with: text)
        }
    }

    // MARK: Tables
    /// Closes the last cell of a table, or returns `false` if the paragraph does not look like one.
    private mutating func closeTable(from start: Int) -> Bool {
        let lines = bytes[start...].split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).map { TableLine($0) }
        let isComplete = lines.last?.text.isEmpty ?? true
        let rows = lines.dropLast(isComplete ? 1 : 0)
        guard let last = rows.last else { return false }

        if zip(rows, rows.dropFirst()).contains(where: { $1.isDelimiterRow && $0.cellCount == $1.cellCount }) {
            if !isComplete, !last.isDelimiterRow {
                _ = closeLastCell(of: last)
            }
            return true
        }

        let previous = rows.dropLast().last
        if let previous, !isComplete, last.isPartialDelimiterRow, last.cellCount <= previous.cellCount, previous.hasSeparator {
            bytes.replaceSubrange(last.text.startIndex..., with: last.delimiterRow(cellCount: previous.cellCount))
            return true
        }
        guard last.startsWithSeparator, !(previous?.startsWithSeparator ?? false) else { return false }
        let prefix = bytes[..<last.text.startIndex].reversed().prefix { $0 != UInt8(ascii: "\n") }.reversed()
        let cellCount = isComplete ? last.cellCount : closeLastCell(of: last)
        guard cellCount > 0 else { return true }
        if !isComplete {
            bytes.append(UInt8(ascii: "\n"))
        }
        // The new line has to belong to the same lists and quotes.
        bytes.append(contentsOf: prefix.map { " \t>".utf8.contains($0) ? $0 : UInt8(ascii: " ") })
        bytes.append(contentsOf: TableLine(text: []).delimiterRow(cellCount: cellCount))
        return true
    }

    /// Returns how many cells the last row has after that. A row without any is removed.
    private mutating func closeLastCell(of row: TableLine) -> Int {
        closeText(from: row.lastCellStart)
        let cellCount = TableLine(bytes[row.text.startIndex...]).cellCount
        if cellCount == 0 {
            bytes.removeSubrange(row.text.startIndex...)
        }
        return cellCount
    }

    private func isSpace(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: " ") || (0x09 ... 0x0D).contains(byte)
    }
}

/// A line of a paragraph that may become a table.
private struct TableLine {
    // MARK: - Public Properties
    /// The line without the characters that belong to lists and quotes.
    let text: ArraySlice<UInt8>

    var startsWithSeparator: Bool { text.first == UInt8(ascii: "|") }
    var hasSeparator: Bool { !separators.isEmpty }
    var lastCellStart: Int { separators.last.map { $0 + 1 } ?? text.startIndex }

    var cellCount: Int { cells.count }

    var isPartialDelimiterRow: Bool {
        !text.isEmpty && text.allSatisfy { "|:- \t\r".utf8.contains($0) }
    }

    var isDelimiterRow: Bool {
        // A line that only consists of `-` is the underline of a heading.
        isPartialDelimiterRow && text.contains { "|:".utf8.contains($0) } && !cells.isEmpty
            && cells.allSatisfy { $0.contains(UInt8(ascii: "-")) }
    }

    // MARK: - Private Properties
    private var separators: [Int] {
        text.indices.filter { index in
            text[index] == UInt8(ascii: "|")
                && text[..<index].reversed().prefix { $0 == UInt8(ascii: "\\") }.count.isMultiple(of: 2)
        }
    }

    private var cells: [ArraySlice<UInt8>] {
        var cells: [ArraySlice<UInt8>] = []
        var start = text.startIndex
        for separator in separators {
            cells.append(text[start ..< separator])
            start = separator + 1
        }
        cells.append(text[start...])
        if startsWithSeparator {
            cells.removeFirst()
        }
        if cells.last?.allSatisfy({ $0 <= UInt8(ascii: " ") }) ?? false {
            cells.removeLast()
        }
        return cells
    }

    // MARK: - Initializers
    init(text: ArraySlice<UInt8>) {
        self.text = text
    }

    init(_ line: ArraySlice<UInt8>) {
        self.text = line.drop { " \t>".utf8.contains($0) }
    }

    // MARK: - Methods
    /// Creates the line below a header with as many cells, and keeps the alignments that are known already.
    func delimiterRow(cellCount: Int) -> [UInt8] {
        let cells = cells
        var row = [UInt8(ascii: "|")]
        for index in 0 ..< cellCount {
            let cell = index < cells.count ? cells[index].filter { $0 > UInt8(ascii: " ") } : []
            row += cell
            if !cell.contains(UInt8(ascii: "-")) {
                row.append(UInt8(ascii: "-"))
            }
            row.append(UInt8(ascii: "|"))
        }
        return row
    }
}
