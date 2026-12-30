public import Foundation

extension MarkdownDocument {
    // MARK: - Private Properties
    private var textLength: Int {
        segments.last.map { NSMaxRange($0.textRange) } ?? 0
    }

    // MARK: - Methods
    /// Creates the formatted text to copy for a selection, as a fragment of HTML.
    ///
    /// Put it on the pasteboard together with ``plainText(in:)``, so that headings, lists and tables survive in apps for
    /// formatted
    /// text. It contains no colors and fonts, because the text should look like the one around it.
    ///
    /// Documents can come from untrusted sources, and nobody sees what is copied. Images are therefore replaced by their
    /// alternative text, because the other app would load them, and only links to websites, mail addresses and phone numbers are
    /// kept.
    ///
    /// - Parameter range: A range in ``text``, in UTF-16 code units. Parts outside of the text are ignored.
    public func html(in range: NSRange) -> String {
        guard let selection = selection(for: range), !selection.isEmpty else { return "" }
        let selected = segments.indices.filter { index in
            let textRange = segments[index].textRange
            return textRange.length == 0
                ? selection.contains(textRange.location)
                : selection.overlaps(textRange.location ..< NSMaxRange(textRange))
        }
        // Without the encoding, some apps expect Latin-1.
        var builder = HTMLBuilder(selection: selection, result: "<meta charset=\"utf-8\">")
        if selection != 0 ..< textLength, Set(selected.map { segments[$0].id.block }).count == 1 {
            // Some words of a list item or a heading are only words.
            for index in selected { builder.append(segments[index], isPartOfText: true) }
        } else {
            for index in selected {
                builder.openContainers(of: segments[index], in: segments[...index])
                builder.append(segments[index], isPartOfText: false)
            }
            builder.closeContainers(keeping: 0)
        }
        return builder.result
    }

    /// Limits a range to the text, or returns `nil` if it is invalid.
    func selection(for range: NSRange) -> Range<Int>? {
        guard range.location != NSNotFound else { return nil }
        let start = min(max(0, range.location), textLength)
        return start ..< start + min(max(0, range.length), textLength - start)
    }
}

/// Collects the selected part of the segments.
private struct HTMLBuilder {
    /// An element that contains segments and is still open.
    struct Container {
        let id: MarkdownBlock.ID
        let tag: String
        var attributes = ""
    }

    // MARK: - Public Properties
    let selection: Range<Int>
    var result: String

    // MARK: - Private Properties
    /// The position in the rendered text.
    private var position = 0
    private var containers: [Container] = []
    private var markers: [MarkdownBlock.ID: MarkdownSegment.Marker] = [:]
    /// The block of the last segment. Long code blocks and tables consist of several segments.
    private var previousBlock: MarkdownBlock.ID?

    // MARK: - Initializers
    init(selection: Range<Int>, result: String) {
        self.selection = selection
        self.result = result
    }

    // MARK: - Methods

    // MARK: Containers
    /// Closes the containers a segment does not belong to, and opens its own ones.
    ///
    /// - Parameter segments: All segments up to this one. The marker of a list item is only known by its first segment.
    mutating func openContainers(of segment: MarkdownSegment, in segments: ArraySlice<MarkdownSegment>) {
        let needed = segment.containers.flatMap { container -> [Container] in
            switch container {
            case let .blockQuote(id):
                return [Container(id: id, tag: "blockquote")]
            case let .footnote(id, _):
                return [Container(id: id, tag: "div")]
            case let .listItem(id, marker, _):
                // Only the first item can have begun before the selection.
                let marker = marker ?? markers[id] ?? segments.marker(ofItem: id)
                markers[id] = marker
                let list = MarkdownBlock.ID(path: id.path.dropLast())
                guard case let .number(number) = marker else {
                    return [Container(id: list, tag: "ul"), Container(id: id, tag: "li")]
                }
                let start = number == 1 ? "" : " start=\"\(number)\""
                return [Container(id: list, tag: "ol", attributes: start), Container(id: id, tag: "li")]
            }
        }
        let common = zip(containers, needed).prefix { $0.id == $1.id }.count
        closeContainers(keeping: common)
        for container in needed[common...] {
            result += "<\(container.tag)\(container.attributes)>"
            containers.append(container)
        }
        for case let marker? in segment.containers.map(\.htmlMarker) {
            result += marker
        }
    }

    mutating func closeContainers(keeping count: Int) {
        while containers.count > count {
            result += "</\(containers.removeLast().tag)>"
        }
    }

    // MARK: Segments
    /// - Parameter isPartOfText: Whether nothing else is copied, so the kind of the block does not matter.
    mutating func append(_ segment: MarkdownSegment, isPartOfText: Bool) {
        position = segment.textRange.location
        defer { previousBlock = segment.id.block }
        switch segment.content {
        case let .paragraph(inlines):
            let isTight = if case .listItem(_, _, isLoose: false) = segment.containers.last { true } else { false }
            append(html(inlines), in: isPartOfText || isTight ? nil : "p")
        case let .heading(level, inlines):
            append(html(inlines), in: isPartOfText ? nil : "h\(min(max(level, 1), 6))")
        case let .code(chunk):
            append(chunk, of: segment.id.block)
        case let .html(source):
            append(html(source), in: "pre")
        case let .math(latex):
            append(html("$$\(latex)$$", insteadOf: MarkdownInline.attachmentCharacter), in: isPartOfText ? nil : "p")
        case let .table(table):
            append(table, of: segment.id.block)
        case .thematicBreak:
            result += "<hr>"
        }
    }

    private mutating func append(_ html: String, in tag: String?) {
        result += tag.map { "<\($0)>\(html)</\($0)>" } ?? html
    }

    private mutating func append(_ chunk: MarkdownSegment.CodeChunk, of block: MarkdownBlock.ID) {
        let code = html(chunk.code)
        let end = "</code></pre>"
        if previousBlock == block {
            result.removeLast(end.count)
            result += "\n\(code)\(end)"
        } else {
            result += "<pre><code>\(code)\(end)"
        }
    }

    private mutating func append(_ table: MarkdownSegment.TableChunk, of block: MarkdownBlock.ID) {
        var rows: [(isHeader: Bool, cells: [String])] = []
        for (index, row) in table.rows.enumerated() {
            // Rows and cells are separated by a single character.
            let start = position
            let cells = row.map { cell in
                defer { position += 1 }
                return html(cell)
            }
            if selection.overlaps(start ..< position) {
                rows.append((table.isFirst && index == 0, cells))
            }
        }
        let end = "</table>"
        if previousBlock == block {
            result.removeLast(end.count)
        } else {
            let continues = !table.isLast && selection.upperBound > position
            if !continues, rows.count == 1, rows[0].cells.count(where: { !$0.isEmpty }) == 1 {
                return result += rows[0].cells.joined()
            }
            result += "<table>"
        }
        for row in rows {
            let tag = row.isHeader ? "th" : "td"
            result += "<tr>"
            for (cell, alignment) in zip(row.cells, table.alignments) {
                result += "<\(tag)\(alignment?.htmlAttribute ?? "")>\(cell)</\(tag)>"
            }
            result += "</tr>"
        }
        result += end
    }

    // MARK: Text
    private mutating func html(_ inlines: [MarkdownInline]) -> String {
        var result = ""
        for inline in inlines {
            switch inline {
            case let .emphasis(children): result += html(children, in: "em")
            case let .strong(children): result += html(children, in: "strong")
            case let .strikethrough(children): result += html(children, in: "s")
            case let .underline(children): result += html(children, in: "u")
            case let .subscript(children): result += html(children, in: "sub")
            case let .superscript(children): result += html(children, in: "sup")
            case let .keyboardInput(keys): result += html(html(keys), in: "kbd")
            case let .link(link): result += html(link)
            case let .image(image): result += html(image.alternativeText, insteadOf: inline.renderedText)
            case let .math(latex): result += html("$\(latex)$", insteadOf: inline.renderedText)
            case let .displayMath(latex): result += html("$$\(latex)$$", insteadOf: inline.renderedText)
            case .code: result += html(html(inline.renderedText), in: "code")
            case .footnoteReference: result += html(html(inline.renderedText), in: "sup")
            case .lineBreak: result += html(inline.renderedText).isEmpty ? "" : "<br>"
            case .text, .html, .softBreak: result += html(inline.renderedText)
            }
        }
        return result
    }

    private mutating func html(_ children: [MarkdownInline], in tag: String) -> String {
        html(html(children), in: tag)
    }

    private func html(_ content: String, in tag: String) -> String {
        content.isEmpty ? "" : "<\(tag)>\(content)</\(tag)>"
    }

    private mutating func html(_ link: MarkdownLink) -> String {
        let content = html(link.content)
        let schemes = ["http", "https", "mailto", "tel"]
        guard !content.isEmpty, let scheme = URL(string: link.destination)?.scheme, schemes.contains(scheme.lowercased()) else {
            return content
        }
        return "<a href=\"\(link.destination.htmlEscaped)\">\(content)</a>"
    }

    /// Returns the selected part of a text and moves on behind it.
    private mutating func html(_ text: String) -> String {
        let length = text.utf16.count
        let selected = selection.clamped(to: position ..< position + length)
        defer { position += length }
        guard !selected.isEmpty else { return "" }
        guard selected.count < length else { return text.htmlEscaped }
        let start = text.utf16.index(text.startIndex, offsetBy: selected.lowerBound - position)
        return String(text[start ..< text.utf16.index(start, offsetBy: selected.count)]).htmlEscaped
    }

    private mutating func html(_ replacement: String, insteadOf renderedText: String) -> String {
        html(renderedText).isEmpty ? "" : replacement.htmlEscaped
    }
}

extension String {
    fileprivate var htmlEscaped: String {
        var result = ""
        result.reserveCapacity(utf8.count)
        for scalar in unicodeScalars {
            switch scalar {
            case "&": result += "&amp;"
            case "<": result += "&lt;"
            case ">": result += "&gt;"
            case "\"": result += "&quot;"
            default: result.unicodeScalars.append(scalar)
            }
        }
        return result
    }
}

extension MarkdownTable.Alignment {
    fileprivate var htmlAttribute: String {
        switch self {
        case .leading: ""
        case .center: " style=\"text-align: center\""
        case .trailing: " style=\"text-align: right\""
        }
    }
}

extension ArraySlice<MarkdownSegment> {
    fileprivate func marker(ofItem id: MarkdownBlock.ID) -> MarkdownSegment.Marker? {
        for segment in reversed() {
            for case .listItem(id, let marker?, _) in segment.containers {
                return marker
            }
        }
        return nil
    }
}

extension MarkdownSegment.Container {
    /// The part of the marker HTML has no element for that other apps understand.
    fileprivate var htmlMarker: String? {
        switch self {
        case .listItem(_, .checkbox(.checked), _): "☑ "
        case .listItem(_, .checkbox(.unchecked), _): "☐ "
        case let .footnote(_, .number(number)?): "<sup>\(number)</sup> "
        case .blockQuote, .listItem, .footnote: nil
        }
    }
}
