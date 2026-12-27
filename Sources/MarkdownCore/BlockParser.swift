internal import cmark_gfm
internal import cmark_gfm_extensions
import Foundation

/// Converts a Markdown source into ``MarkdownBlock`` values.
enum BlockParser {
    /// Nesting beyond this depth is shown as plain text.
    ///
    /// The source is often untrusted, and walking a deeper tree could overflow the small stack of a background thread.
    static let maximumDepth = 48

    static func parse(_ source: String, options: MarkdownParsingOptions) -> [MarkdownBlock] {
        cmark_gfm_core_extensions_ensure_registered()

        var flags = CMARK_OPT_UNSAFE | CMARK_OPT_STRIKETHROUGH_DOUBLE_TILDE
        if options.parsesFootnotes {
            flags |= CMARK_OPT_FOOTNOTES
        }
        guard let parser = cmark_parser_new(flags) else { return [] }
        defer { cmark_parser_free(parser) }

        for name in ["table", "strikethrough", "autolink", "tasklist"] {
            if let syntaxExtension = cmark_find_syntax_extension(name) {
                cmark_parser_attach_syntax_extension(parser, syntaxExtension)
            }
        }

        var source = source
        return source.withUTF8 { utf8 in
            utf8.withMemoryRebound(to: CChar.self) { buffer in
                cmark_parser_feed(parser, buffer.baseAddress, buffer.count)
            }
            guard let root = cmark_parser_finish(parser) else { return [] }
            defer { cmark_node_free(root) }
            return TreeConverter(source: utf8).blocks(in: root)
        }
    }
}

private struct TreeConverter {
    typealias Node = UnsafeMutablePointer<cmark_node>

    let source: UnsafeBufferPointer<UInt8>
    /// The UTF-8 offset at which every line starts.
    let lineStarts: [Int]

    init(source: UnsafeBufferPointer<UInt8>) {
        self.source = source
        var starts = [0]
        for (offset, byte) in source.enumerated() where byte == UInt8(ascii: "\n") {
            starts.append(offset + 1)
        }
        self.lineStarts = starts
    }

    func blocks(in root: Node) -> [MarkdownBlock] {
        var footnoteCount = 0
        return children(of: root).enumerated().compactMap { index, node in
            if type(of: node) == CMARK_NODE_FOOTNOTE_DEFINITION {
                footnoteCount += 1
            }
            return block(node, id: MarkdownBlock.ID(path: [index]), depth: 0, footnoteNumber: footnoteCount)
        }
    }

    // MARK: Blocks
    private func block(_ node: Node, id: MarkdownBlock.ID, depth: Int, footnoteNumber: Int = 0) -> MarkdownBlock? {
        let range = sourceRange(of: node)
        guard depth < BlockParser.maximumDepth else {
            return MarkdownBlock(id: id, kind: .paragraph([.text(text(in: range))]), sourceRange: range)
        }
        guard let kind = kind(of: node, id: id, depth: depth, footnoteNumber: footnoteNumber) else { return nil }
        return MarkdownBlock(id: id, kind: kind, sourceRange: range)
    }

    private func kind(of node: Node, id: MarkdownBlock.ID, depth: Int, footnoteNumber: Int) -> MarkdownBlock.Kind? {
        switch type(of: node) {
        case CMARK_NODE_PARAGRAPH:
            return .paragraph(inlines(in: node, depth: depth))
        case CMARK_NODE_HEADING:
            return .heading(level: Int(cmark_node_get_heading_level(node)), inlines(in: node, depth: depth))
        case CMARK_NODE_BLOCK_QUOTE:
            return .blockQuote(blocks(in: node, parent: id, depth: depth))
        case CMARK_NODE_LIST:
            return .list(list(node, id: id, depth: depth))
        case CMARK_NODE_CODE_BLOCK:
            return .codeBlock(codeBlock(node))
        case CMARK_NODE_HTML_BLOCK:
            return .html(literal(of: node).trimmingSuffix("\n"))
        case CMARK_NODE_THEMATIC_BREAK:
            return .thematicBreak
        case CMARK_NODE_FOOTNOTE_DEFINITION:
            return .footnote(MarkdownFootnote(
                number: footnoteNumber,
                label: literal(of: node),
                blocks: blocks(in: node, parent: id, depth: depth),
            ))
        default:
            return extensionType(of: node) == "table" ? .table(table(node, depth: depth)) : nil
        }
    }

    private func blocks(in node: Node, parent: MarkdownBlock.ID, depth: Int) -> [MarkdownBlock] {
        children(of: node).enumerated().compactMap { index, child in
            block(child, id: parent.appending(index), depth: depth + 1)
        }
    }

    private func list(_ node: Node, id: MarkdownBlock.ID, depth: Int) -> MarkdownList {
        let items = children(of: node).enumerated().map { index, item in
            let checkbox: MarkdownList.Checkbox? =
                if extensionType(of: item) == "tasklist" {
                    cmark_gfm_extensions_get_tasklist_item_checked(item) ? .checked : .unchecked
                } else {
                    nil
                }
            return MarkdownList.Item(
                checkbox: checkbox,
                blocks: blocks(in: item, parent: id.appending(index), depth: depth),
            )
        }
        return MarkdownList(
            start: cmark_node_get_list_type(node) == CMARK_ORDERED_LIST ? Int(cmark_node_get_list_start(node)) : nil,
            isLoose: cmark_node_get_list_tight(node) == 0,
            items: items,
        )
    }

    private func codeBlock(_ node: Node) -> MarkdownCodeBlock {
        let info = string(cmark_node_get_fence_info(node))
        let language = info.split(whereSeparator: \.isWhitespace).first.map(String.init)
        return MarkdownCodeBlock(language: language, code: literal(of: node).trimmingSuffix("\n"))
    }

    private func table(_ node: Node, depth: Int) -> MarkdownTable {
        let columnCount = Int(cmark_gfm_extensions_get_table_columns(node))
        let rawAlignments = cmark_gfm_extensions_get_table_alignments(node)
        let alignments: [MarkdownTable.Alignment?] = (0 ..< columnCount).map { column in
            switch rawAlignments?[column] {
            case UInt8(ascii: "l"): .leading
            case UInt8(ascii: "c"): .center
            case UInt8(ascii: "r"): .trailing
            default: nil
            }
        }
        var rows = children(of: node).map { row in
            var cells = children(of: row).prefix(columnCount).map { inlines(in: $0, depth: depth) }
            cells.append(contentsOf: Array(repeating: [], count: columnCount - cells.count))
            return cells
        }
        let header = rows.isEmpty ? [] : rows.removeFirst()
        return MarkdownTable(alignments: alignments, header: header, rows: rows)
    }

    // MARK: Inlines
    private func inlines(in node: Node, depth: Int) -> [MarkdownInline] {
        var result: [MarkdownInline] = []
        for child in children(of: node) {
            guard let inline = inline(child, depth: depth + 1) else { continue }
            // cmark splits text at every special character. Merging keeps the tree small.
            if case let .text(text) = inline, case let .text(previous) = result.last {
                result[result.count - 1] = .text(previous + text)
            } else {
                result.append(inline)
            }
        }
        return result
    }

    private func inline(_ node: Node, depth: Int) -> MarkdownInline? {
        guard depth < BlockParser.maximumDepth else {
            return .text(plainText(of: node))
        }
        switch type(of: node) {
        case CMARK_NODE_TEXT: return .text(literal(of: node))
        case CMARK_NODE_CODE: return .code(literal(of: node))
        case CMARK_NODE_HTML_INLINE: return .html(literal(of: node))
        case CMARK_NODE_SOFTBREAK: return .softBreak
        case CMARK_NODE_LINEBREAK: return .lineBreak
        case CMARK_NODE_EMPH: return .emphasis(inlines(in: node, depth: depth))
        case CMARK_NODE_STRONG: return .strong(inlines(in: node, depth: depth))
        case CMARK_NODE_LINK:
            return .link(MarkdownLink(
                destination: string(cmark_node_get_url(node)),
                title: title(of: node),
                content: inlines(in: node, depth: depth),
            ))
        case CMARK_NODE_IMAGE:
            return .image(MarkdownImage(
                source: string(cmark_node_get_url(node)),
                title: title(of: node),
                alternativeText: plainText(of: node),
            ))
        case CMARK_NODE_FOOTNOTE_REFERENCE:
            let label = cmark_node_parent_footnote_def(node).map { literal(of: $0) } ?? ""
            return .footnoteReference(number: Int(literal(of: node)) ?? 0, label: label)
        default:
            return extensionType(of: node) == "strikethrough" ? .strikethrough(inlines(in: node, depth: depth)) : nil
        }
    }

    /// Collects the text below a node without recursion, so it is safe at any depth.
    private func plainText(of node: Node) -> String {
        guard let iterator = cmark_iter_new(node) else { return "" }
        defer { cmark_iter_free(iterator) }
        var result = ""
        while true {
            let event = cmark_iter_next(iterator)
            if event == CMARK_EVENT_DONE { return result }
            guard event == CMARK_EVENT_ENTER, let current = cmark_iter_get_node(iterator) else { continue }
            switch type(of: current) {
            case CMARK_NODE_TEXT, CMARK_NODE_CODE, CMARK_NODE_HTML_INLINE: result += literal(of: current)
            case CMARK_NODE_SOFTBREAK, CMARK_NODE_LINEBREAK: result += " "
            default: break
            }
        }
    }

    // MARK: Node access
    private func children(of node: Node) -> [Node] {
        Array(sequence(first: cmark_node_first_child(node)) { cmark_node_next($0) }.prefix { $0 != nil }.compactMap(\.self))
    }

    private func type(of node: Node) -> cmark_node_type {
        cmark_node_get_type(node)
    }

    /// The name of a node that belongs to a syntax extension.
    ///
    /// The type constants of the extensions are mutable C globals, which Swift 6 cannot access safely.
    private func extensionType(of node: Node) -> String {
        string(cmark_node_get_type_string(node))
    }

    private func literal(of node: Node) -> String {
        string(cmark_node_get_literal(node))
    }

    private func title(of node: Node) -> String? {
        let title = string(cmark_node_get_title(node))
        return title.isEmpty ? nil : title
    }

    private func string(_ pointer: UnsafePointer<CChar>?) -> String {
        pointer.map { String(cString: $0) } ?? ""
    }

    // MARK: Source positions
    private func sourceRange(of node: Node) -> Range<Int> {
        let lower = offset(line: Int(cmark_node_get_start_line(node)), column: Int(cmark_node_get_start_column(node)) - 1)
        let upper = offset(line: Int(cmark_node_get_end_line(node)), column: Int(cmark_node_get_end_column(node)))
        return lower ..< max(lower, upper)
    }

    /// Converts a position into a UTF-8 offset. `line` starts at 1 and `column` at 0.
    private func offset(line: Int, column: Int) -> Int {
        guard line >= 1, line <= lineStarts.count else { return line < 1 ? 0 : source.count }
        return min(source.count, lineStarts[line - 1] + max(0, column))
    }

    private func text(in range: Range<Int>) -> String {
        String(decoding: source[range], as: UTF8.self)
    }
}

extension String {
    fileprivate func trimmingSuffix(_ suffix: String) -> String {
        hasSuffix(suffix) ? String(dropLast(suffix.count)) : self
    }
}
