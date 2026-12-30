#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore

/// Finds words, lines and paragraphs in a document. All offsets refer to ``MarkdownDocument/text``.
@MainActor
struct TextNavigator {
    struct Movement: Hashable {
        enum Distance: Hashable {
            case character
            case word
            case lineBoundary
            case line
            case paragraph
            case page
            case document

            /// Whether text that is already selected stays selected if the movement passes the other end.
            var keepsSelection: Bool {
                switch self {
                case .character, .line, .page: false
                case .word, .lineBoundary, .paragraph, .document: true
                }
            }
        }

        enum Direction: Hashable {
            case backward
            case forward
            /// Towards the beginning or the end, depending on the writing direction.
            case left
            case right
        }

        let distance: Distance
        let direction: Direction
    }

    /// An insertion point.
    struct Position: Equatable {
        var offset: Int
        /// The caret at the end of a wrapped line. Without it, the offset belongs to the beginning of the next line.
        var lineEnd: CGRect?
        /// The horizontal position to return to when moving through lines of different lengths.
        var column: CGFloat?
    }

    private struct Paragraph {
        let start: Int
        let text: NSString

        var end: Int { start + text.length }
    }

    // MARK: - Public Properties
    let document: MarkdownDocument
    let layout: DocumentLayout
    var customBlocks: CustomBlockController?

    var length: Int {
        document.segments.last.map { NSMaxRange($0.textRange) } ?? 0
    }

    // MARK: - Methods

    // MARK: Points
    /// The insertion point for a selection that reaches to a point.
    func offset(at point: CGPoint) -> Int {
        // Like in other text views, everything is selected up to the beginning or the end outside of the text.
        guard let first = layout.units.first, let last = layout.units.last, point.y >= first.frame.minY else { return 0 }
        return point.y > last.frame.maxY ? length : layout.textOffset(closestTo: point)
    }

    /// The character under a point, or the closest one in the same line.
    func character(at point: CGPoint) -> Int {
        let offset = layout.textOffset(closestTo: point)
        guard let paragraph = paragraphText(at: offset), offset > paragraph.start else { return offset }
        // The insertion point after a character is also the closest one to its second half.
        let previous = paragraph.text.rangeOfComposedCharacterSequence(at: offset - paragraph.start - 1)
        let range = NSRange(location: previous.location + paragraph.start, length: previous.length)
        let isInside = layout.textRects(for: range).contains { $0.contains(point) }
        return isInside || offset == paragraph.end ? range.location : offset
    }

    /// Whether a point is on top of the highlight of a selection.
    func contains(_ point: CGPoint, in range: NSRange) -> Bool {
        let line = CGRect(x: 0, y: point.y, width: layout.width, height: 0)
        return layout.selectionRects(for: layout.visiblePart(of: range, in: line)).contains { $0.contains(point) }
    }

    // MARK: Ranges
    func word(at offset: Int) -> NSRange {
        guard let paragraph = paragraphText(at: offset), paragraph.text.length > 0 else {
            return NSRange(location: offset, length: 0)
        }
        let index = min(offset - paragraph.start, paragraph.text.length - 1)
        let word = NSAttributedString(string: paragraph.text as String).doubleClick(at: index)
        return NSRange(location: word.location + paragraph.start, length: word.length)
    }

    /// The paragraph without its line break. Every line of a code block and every cell of a table counts as one.
    func paragraph(at offset: Int) -> NSRange {
        guard let paragraph = paragraphText(at: offset) else { return NSRange(location: offset, length: 0) }
        return NSRange(location: paragraph.start, length: paragraph.text.length)
    }

    private func paragraphText(at offset: Int) -> Paragraph? {
        if let cell = layout.tableCell(at: offset) {
            return Paragraph(start: cell.range.location, text: segmentText(in: cell.range))
        }
        guard let index = layout.unitIndex(forTextOffset: offset) else { return nil }
        let range = layout.units[index].segment.textRange
        let text = segmentText(in: range)
        var (start, end) = (0, 0)
        text.getParagraphStart(&start, end: nil, contentsEnd: &end, for: NSRange(
            location: min(max(0, offset - range.location), range.length),
            length: 0,
        ))
        let paragraph = NSRange(location: start, length: end - start)
        return Paragraph(start: range.location + start, text: text.substring(with: paragraph) as NSString)
    }

    private func segmentText(in range: NSRange) -> NSString {
        guard let range = Range(range, in: document.text) else { return "" }
        return String(document.text[range]) as NSString
    }

    // MARK: Movements
    func isForward(_ direction: Movement.Direction, at offset: Int) -> Bool {
        switch direction {
        case .backward: false
        case .forward: true
        case .left, .right: isRightToLeft(at: offset) == (direction == .left)
        }
    }

    private func isRightToLeft(at offset: Int) -> Bool {
        guard let index = layout.unitIndex(forTextOffset: offset) else { return false }
        let unit = layout.units[index]
        return switch unit.segment.content {
        // Code is never mirrored, not even in an Arabic document.
        case .code, .html: false
        default: unit.key.identity.isRightToLeft
        }
    }

    func position(moving movement: Movement, from position: Position, pageHeight: CGFloat) -> Position {
        let isForward = isForward(movement.direction, at: position.offset)
        let result = self.position(moving: movement.distance, isForward: isForward, from: position, pageHeight: pageHeight)
        // There is no text in the view of an app that the insertion point could be in.
        guard let block = customBlocks?.blockAround(result.offset) else { return result }
        return Position(offset: isForward ? NSMaxRange(block) : block.location)
    }

    private func position(
        moving distance: Movement.Distance,
        isForward: Bool,
        from position: Position,
        pageHeight: CGFloat,
    ) -> Position {
        let offset = position.offset
        switch distance {
        case .character: return Position(offset: character(after: offset, isForward: isForward))
        case .word: return Position(offset: word(after: offset, isForward: isForward))
        case .lineBoundary: return lineBoundary(of: position, isEnd: isForward)
        case .line: return line(after: position, isForward: isForward, distance: 0)
        case .page: return line(after: position, isForward: isForward, distance: pageHeight)
        case .paragraph: return Position(offset: paragraphBoundary(after: offset, isForward: isForward))
        case .document: return Position(offset: isForward ? length : 0)
        }
    }

    private func character(after offset: Int, isForward: Bool) -> Int {
        guard let paragraph = paragraphText(at: offset) else { return offset }
        let index = offset - paragraph.start
        guard isForward ? index < paragraph.text.length : index > 0 else {
            // The line break.
            return min(max(0, offset + (isForward ? 1 : -1)), length)
        }
        let character = paragraph.text.rangeOfComposedCharacterSequence(at: isForward ? index : index - 1)
        return paragraph.start + (isForward ? NSMaxRange(character) : character.location)
    }

    private func word(after offset: Int, isForward: Bool) -> Int {
        var offset = offset
        while let paragraph = paragraphText(at: offset) {
            let index = offset - paragraph.start
            let rest = isForward ? paragraph.text.substring(from: index) : paragraph.text.substring(to: index)
            if rest.contains(where: \.isWholeWordCharacter) {
                return paragraph.start + NSAttributedString(string: paragraph.text as String)
                    .nextWord(from: index, forward: isForward)
            }
            // The next word is in another paragraph.
            offset = isForward ? paragraph.end + 1 : paragraph.start - 1
            guard 0 ... length ~= offset else { return isForward ? length : 0 }
        }
        return offset
    }

    private func paragraphBoundary(after offset: Int, isForward: Bool) -> Int {
        guard let current = paragraphText(at: offset) else { return offset }
        guard offset == (isForward ? current.end : current.start) else { return isForward ? current.end : current.start }
        let next = min(max(0, offset + (isForward ? 1 : -1)), length)
        return paragraphText(at: next).map { isForward ? $0.end : $0.start } ?? next
    }

    /// The caret of a position, which can be at the end of the previous line.
    func caretRect(for position: Position) -> CGRect {
        position.lineEnd ?? layout.caretRect(at: position.offset)
    }

    private func lineBoundary(of position: Position, isEnd: Bool) -> Position {
        var caret = caretRect(for: position)
        let isRight = isEnd != isRightToLeft(at: position.offset)
        if let cell = layout.tableCell(at: position.offset) {
            caret.origin.x = isRight ? cell.frame.maxX - 1 : cell.frame.minX + 1
        } else {
            // Far outside, because code can be wider than the document.
            caret.origin.x = isRight ? 100_000 : -100_000
        }
        let offset = layout.textOffset(closestTo: CGPoint(x: caret.minX, y: caret.midY))
        // The end of a wrapped line is also the beginning of the next one.
        let isLineEnd = isEnd && layout.caretRect(at: offset).minY > caret.minY
        return Position(offset: offset, lineEnd: isLineEnd ? caret : nil)
    }

    /// - Parameter distance: The distance to move in addition to a single line.
    private func line(after position: Position, isForward: Bool, distance: CGFloat) -> Position {
        let caret = caretRect(for: position)
        let column = position.column ?? caret.minX
        var y = isForward ? caret.maxY + 1 + distance : caret.minY - 1 - distance
        if distance == 0, var index = layout.unitIndex(closestTo: caret.midY) {
            if let line = layout.line(nextTo: caret, inUnitAt: index, isBelow: isForward) {
                y = line
            } else {
                // Skips the space between two blocks and units without text.
                repeat {
                    index += isForward ? 1 : -1
                    guard layout.units.indices.contains(index) else {
                        return Position(offset: isForward ? length : 0, column: column)
                    }
                } while layout.units[index].isRule || layout.units[index].isHidden
                y = isForward ? layout.units[index].frame.minY + 1 : layout.units[index].frame.maxY - 1
            }
        }
        return Position(offset: self.offset(at: CGPoint(x: column, y: y)), column: column)
    }
}

extension Character {
    /// Whether the character belongs to a word or stands for one, unlike a space or a period.
    fileprivate var isWholeWordCharacter: Bool {
        !isWhitespace && !isPunctuation
    }
}

extension LayoutUnit {
    fileprivate var isRule: Bool {
        if case .thematicBreak = segment.content { true } else { false }
    }
}

extension DocumentLayout {
    /// The part of a range that has to be highlighted in an area. A long selection only costs as much as what is visible.
    func visiblePart(of range: NSRange, in area: CGRect) -> NSRange {
        let visible = units[unitIndices(in: area)]
        guard let first = visible.first, let last = visible.last else { return NSRange(location: range.location, length: 0) }
        // The line break belongs to it, because it decides whether the last line is highlighted up to the edge.
        let start = max(range.location, first.segment.textRange.location)
        let end = min(NSMaxRange(range), NSMaxRange(last.segment.textRange) + 1)
        return NSRange(location: start, length: max(0, end - start))
    }
}
#endif
