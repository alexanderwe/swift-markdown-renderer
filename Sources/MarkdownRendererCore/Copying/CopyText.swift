public import Foundation

extension MarkdownDocument {
    /// Returns the code of a block as it is written in the source, without the line break before the closing fence.
    package func code(of block: MarkdownBlock.ID) -> String {
        segments.lazy.compactMap { segment -> String? in
            guard segment.id.block == block, case let .code(chunk) = segment.content else { return nil }
            return chunk.code
        }
        .joined(separator: "\n")
    }

    /// Creates the plain text to copy for a selection.
    ///
    /// Unlike ``text``, it also makes sense without the rendering:
    /// - Images are replaced by their alternative text, and formulas by their LaTeX source with delimiters.
    /// - List items and footnotes get their marker, and nested ones are indented. This does not happen if the selection lies
    ///   within a single block of a longer document, because then only its text is of interest.
    /// - The cells of a table are separated by tabs, so that they can be pasted into a spreadsheet. Line breaks within a cell
    ///   become spaces for the same reason.
    ///
    /// - Parameter range: A range in ``text``, in UTF-16 code units. Parts outside of the text are ignored.
    public func plainText(in range: NSRange) -> String {
        guard let selection = selection(for: range),
              let length = segments.last.map({ NSMaxRange($0.textRange) }) else { return "" }
        var result = ""
        var block = segments[..<0]
        for (index, segment) in segments.enumerated() {
            if segment.id.block != block.first?.id.block {
                // Long code blocks and tables consist of several segments, but count as one element of a list.
                block = segments[index...].prefix { $0.id.block == segment.id.block }
            }
            let start = segment.textRange.location
            guard start <= selection.upperBound else { break }
            guard NSMaxRange(segment.textRange) >= selection.lowerBound else { continue }
            if selection.contains(start - 1) {
                result += "\n"
            }

            var builder = CopyTextBuilder(selection: selection, position: start)
            builder.append(segment.content)
            let blockStart = block.first?.textRange.location ?? start
            let blockEnd = block.last.map { NSMaxRange($0.textRange) } ?? start
            let reachesBeyond = selection.lowerBound < blockStart || selection.upperBound > blockEnd
            if selection.lowerBound <= blockStart, reachesBeyond || selection == 0 ..< length,
               selection.upperBound > start || segment.textRange.length == 0
            {
                result += segment.containers.map(\.copyPrefix).joined()
                let indentation = segment.containers.map(\.copyIndentation).joined()
                result += builder.result.replacing("\n", with: "\n" + indentation)
            } else {
                result += builder.result
            }
        }
        return result
    }
}

/// Collects the selected part of a segment.
private struct CopyTextBuilder {
    // MARK: - Public Properties
    let selection: Range<Int>
    /// The position in the rendered text.
    var position: Int
    var result = ""

    // MARK: - Private Properties
    private var lineBreak = "\n"

    // MARK: - Initializers
    init(selection: Range<Int>, position: Int) {
        self.selection = selection
        self.position = position
    }

    // MARK: - Methods
    mutating func append(_ content: MarkdownSegment.Content) {
        switch content {
        case let .paragraph(inlines), let .heading(_, inlines): append(inlines)
        case let .code(chunk): append(chunk.code)
        case let .html(html): append(html)
        case let .math(latex): append("$$\(latex)$$", insteadOf: MarkdownInline.attachmentCharacter)
        case let .table(table): append(table)
        case .thematicBreak: break
        }
    }

    private mutating func append(_ table: MarkdownSegment.TableChunk) {
        lineBreak = " "
        for (rowIndex, row) in table.rows.enumerated() {
            if rowIndex > 0 {
                append("\n")
            }
            for (columnIndex, cell) in row.enumerated() {
                if columnIndex > 0 {
                    append("\t")
                }
                append(cell)
            }
        }
    }

    private mutating func append(_ inlines: [MarkdownInline]) {
        for inline in inlines {
            switch inline {
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children): append(children)
            case let .link(link): append(link.content)
            case let .image(image): append(image.alternativeText, insteadOf: inline.renderedText)
            case let .math(latex): append("$\(latex)$", insteadOf: inline.renderedText)
            case let .displayMath(latex): append("$$\(latex)$$", insteadOf: inline.renderedText)
            case .lineBreak: append(lineBreak, insteadOf: inline.renderedText)
            case .text, .code, .html, .keyboardInput, .footnoteReference, .softBreak: append(inline.renderedText)
            }
        }
    }

    private mutating func append(_ text: String) {
        let length = text.utf16.count
        let selected = selection.clamped(to: position ..< position + length)
        if selected.count == length {
            result += text
        } else if !selected.isEmpty {
            let start = text.utf16.index(text.startIndex, offsetBy: selected.lowerBound - position)
            result += text[start ..< text.utf16.index(start, offsetBy: selected.count)]
        }
        position += length
    }

    private mutating func append(_ replacement: String, insteadOf renderedText: String) {
        let length = renderedText.utf16.count
        if selection.overlaps(position ..< position + length) {
            result += replacement
        }
        position += length
    }
}

extension MarkdownSegment.Container {
    /// The marker of a list item or footnote, or the space below it.
    fileprivate var copyPrefix: String {
        switch self {
        case let .listItem(_, marker?, _), let .footnote(_, marker?): marker.copyText
        case .blockQuote, .listItem, .footnote: copyIndentation
        }
    }

    fileprivate var copyIndentation: String {
        switch self {
        case .blockQuote: ""
        case .listItem, .footnote: "    "
        }
    }
}

extension MarkdownSegment.Marker {
    fileprivate var copyText: String {
        switch self {
        case .bullet: "- "
        case let .number(number): "\(number). "
        case .checkbox(.checked): "- [x] "
        case .checkbox(.unchecked): "- [ ] "
        }
    }
}
