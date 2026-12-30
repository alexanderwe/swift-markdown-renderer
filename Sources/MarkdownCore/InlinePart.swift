internal import cmark_gfm

/// A part of a text, after the opening tags in it have found their closing ones.
///
/// cmark reports every tag as a node of its own, next to the text between them.
enum InlinePart {
    typealias Node = TreeConverter.Node

    case node(Node)
    /// A text without the spaces next to a line break.
    case text(Node, UnsafeBufferPointer<UInt8>)
    case lineBreak(tag: Node)
    case element(InlineTag.Element, opening: Node, closing: Node, [InlinePart])
}

/// Finds the elements in the children of a node.
///
/// Tags belong together if they have the same name and the same parent. Those in `**<u>a**</u>` do not, so they stay text.
private struct InlineTagMatcher {
    typealias Node = TreeConverter.Node

    // MARK: - Private Properties
    private let nodes: [Node]
    private let tags: [InlineTag?]
    /// The positions of closing tags by the position of their opening one.
    private var closings: [Int: Int] = [:]

    // MARK: - Initializers
    init(_ nodes: [Node]) {
        self.nodes = nodes
        self.tags = nodes.map { node in
            cmark_node_get_type(node) == CMARK_NODE_HTML_INLINE ? InlineTag(node.pointee.as.literal.bytes) : nil
        }
        matchTags()
    }

    // MARK: - Methods
    private mutating func matchTags() {
        var open: [(index: Int, name: String)] = []
        // Without the counts, every closing tag could mean looking at all the open ones.
        var openCounts: [String: Int] = [:]
        for (index, tag) in tags.enumerated() {
            switch tag {
            case let .opening(_, name):
                open.append((index, name))
                openCounts[name, default: 0] += 1
            case let .closing(_, name) where openCounts[name, default: 0] > 0:
                while let last = open.popLast() {
                    openCounts[last.name, default: 0] -= 1
                    guard last.name == name else { continue }
                    // There is nothing to format in an empty element, so its tags are probably meant as text.
                    if index > last.index + 1 { closings[last.index] = index }
                    break
                }
            case .closing, .lineBreak, nil:
                break
            }
        }
    }

    func parts(depth: Int) -> [InlinePart] {
        parts(in: nodes.indices, depth: depth)
    }

    private func parts(in range: Range<Int>, depth: Int) -> [InlinePart] {
        var parts: [InlinePart] = []
        var index = range.lowerBound
        var followsLineBreak = false
        while index < range.upperBound {
            let node = nodes[index]
            if case let .opening(element, _) = tags[index], let closing = closings[index], depth + 1 < BlockParser.maximumDepth {
                let children = self.parts(in: index + 1 ..< closing, depth: depth + 1)
                parts.append(.element(element, opening: node, closing: nodes[closing], children))
                index = closing
                followsLineBreak = false
            } else if tags[index] == .lineBreak {
                parts.removeSpacesAtEnd()
                parts.append(.lineBreak(tag: node))
                followsLineBreak = true
            } else if followsLineBreak, let text = InlinePart.node(node).spacesOrText {
                // Like after a line break of Markdown, the next line does not begin with a space.
                let visible = UnsafeBufferPointer(rebasing: text.drop { $0 == UInt8(ascii: " ") })
                if !visible.isEmpty {
                    parts.append(.text(node, visible))
                    followsLineBreak = false
                }
            } else {
                parts.append(.node(node))
                followsLineBreak = false
            }
            index += 1
        }
        return parts
    }
}

extension InlinePart {
    /// The bytes of a text, which are empty for a line ending that is shown as a space, or `nil` for everything else.
    fileprivate var spacesOrText: UnsafeBufferPointer<UInt8>? {
        switch self {
        case let .node(node) where cmark_node_get_type(node) == CMARK_NODE_TEXT: node.pointee.as.literal.bytes
        case let .node(node) where cmark_node_get_type(node) == CMARK_NODE_SOFTBREAK: UnsafeBufferPointer(start: nil, count: 0)
        case let .text(_, text): text
        case .node, .lineBreak, .element: nil
        }
    }

    fileprivate var node: Node {
        switch self {
        case let .node(node), let .text(node, _), let .lineBreak(node), let .element(_, node, _, _): node
        }
    }
}

extension [InlinePart] {
    fileprivate mutating func removeSpacesAtEnd() {
        while let last, let text = last.spacesOrText {
            guard let end = text.lastIndex(where: { $0 != UInt8(ascii: " ") }) else {
                removeLast()
                continue
            }
            if end + 1 < text.count {
                self[count - 1] = .text(last.node, UnsafeBufferPointer(rebasing: text[...end]))
            }
            return
        }
    }
}

extension TreeConverter {
    /// Returns the parts of a text that contains tags, or `nil` for all other texts, whose children are its parts.
    func parts(of parent: Node, depth: Int) -> [InlinePart]? {
        guard parsesInlineHTML, children(of: parent).contains(where: { type(of: $0) == CMARK_NODE_HTML_INLINE }) else {
            return nil
        }
        var parts = InlineTagMatcher(Array(children(of: parent))).parts(depth: depth)
        // As in a browser, a line break at the end of a block does not add an empty line.
        if case .lineBreak = parts.last,
           type(of: parent).rawValue & UInt32(CMARK_NODE_TYPE_MASK) == UInt32(CMARK_NODE_TYPE_BLOCK)
        {
            parts.removeLast()
        }
        return parts
    }

    /// Whether a block of HTML contains nothing but `<br>`, which people write to add some space.
    func containsOnlyLineBreaks(_ html: String) -> Bool {
        parsesInlineHTML && html.utf8.split(separator: UInt8(ascii: "\n")).allSatisfy { line in
            let tag = line.drop { " \t\r".utf8.contains($0) }
            return InlineTag(tag) == .lineBreak
                && tag.drop { $0 != UInt8(ascii: ">") }.dropFirst().allSatisfy { " \t\r".utf8.contains($0) }
        }
    }
}

extension InlineTag.Element {
    /// Converts an element, which can consist of several inlines if it has no meaning of its own.
    func inlines(containing content: [MarkdownInline]) -> [MarkdownInline] {
        switch self {
        case .emphasis: [.emphasis(content)]
        case .strong: [.strong(content)]
        case .strikethrough: [.strikethrough(content)]
        case .underline: [.underline(content)]
        case .subscript: [.subscript(content)]
        case .superscript: [.superscript(content)]
        case .keyboardInput:
            // A shortcut can contain an element for every key. Only those are shown as keys then.
            if content.count == 1, case let .text(keys) = content[0] { [.keyboardInput(keys)] } else { content }
        }
    }
}
