import Foundation
public import MarkdownRendererCore

/// A block that is shown by a view of the app.
public struct MarkdownCustomBlock<Content: Sendable & Hashable>: Sendable, Hashable {
    /// The parsed block, for example a ``MarkdownRendererCore/MarkdownCodeBlock``.
    public let content: Content

    /// The Markdown source, including the fences around code and the delimiters of a formula.
    public let source: String

    /// Whether the whole block has been received. While it is `false`, the content can still grow, and code can break off in the
    /// middle of a line.
    ///
    /// This is only known if the document comes from a source with `isComplete: false`, from a ``MarkdownStream``, or from
    /// ``MarkdownRendererCore/MarkdownIncrementalParser/provisionalDocument``. All other documents are complete.
    public let isComplete: Bool
}

/// The place of a block with a view of the app in a document.
struct CustomBlock: Sendable, Identifiable {
    /// The first segment, which stands for the whole block.
    let id: MarkdownSegment.ID
    let kind: CustomBlockKind
    /// The indices in ``MarkdownRendererCore/MarkdownDocument/segments``. Long code blocks and tables have more than one.
    fileprivate(set) var segments: Range<Int>
    /// The position in ``MarkdownRendererCore/MarkdownDocument/text``.
    fileprivate(set) var textRange: NSRange
}

extension MarkdownDocument {
    /// The blocks of certain kinds from top to bottom.
    ///
    /// - Parameter kinds: If several of them include a block, the most specific one counts.
    func customBlocks(of kinds: Set<CustomBlockKind>) -> [CustomBlock] {
        guard !kinds.isEmpty else { return [] }
        var blocks: [CustomBlock] = []
        for (index, segment) in segments.enumerated() {
            if let last = blocks.last, last.segments.upperBound == index, last.id == segment.blockStart {
                blocks[blocks.count - 1].segments = last.segments.lowerBound ..< index + 1
                blocks[blocks.count - 1].textRange = NSUnionRange(last.textRange, segment.textRange)
            } else if let kind = segment.content.customBlockKinds(isGrowing: isProvisional && index == segments.count - 1)
                .first(where: kinds.contains)
            {
                blocks.append(CustomBlock(
                    id: segment.id,
                    kind: kind,
                    segments: index ..< index + 1,
                    textRange: segment.textRange,
                ))
            }
        }
        return blocks
    }

    func content<Content>(of block: CustomBlock, as type: MarkdownBlockType<Content>) -> MarkdownCustomBlock<Content>? {
        guard let content = type.content(segments[block.segments]), let parsed = self.block(block.id.block) else { return nil }
        let source = source(of: block, in: parsed)
        return MarkdownCustomBlock(
            content: content,
            source: source,
            isComplete: !isProvisional || hasContent(after: block, in: parsed) || block.kind.isClosed(source),
        )
    }

    // MARK: Source
    private func source(of block: CustomBlock, in parsed: MarkdownBlock) -> String {
        if case .paragraph = parsed.kind, case let .math(latex) = segments[block.segments.lowerBound].content {
            // Next to text in the same paragraph, only the formula itself is known.
            return "$$\(latex)$$"
        }
        if case .paragraph = parsed.kind, let html = segments[block.segments.lowerBound].content.html(isGrowing: true) {
            return html
        }
        let utf8 = source.utf8
        let start = utf8.index(utf8.startIndex, offsetBy: parsed.sourceRange.lowerBound)
        return String(source[start ..< utf8.index(utf8.startIndex, offsetBy: parsed.sourceRange.upperBound)])
    }

    /// Whether something else has been received after a block. The source alone does not tell, because it can end with the
    /// beginning of a closing fence.
    private func hasContent(after block: CustomBlock, in parsed: MarkdownBlock) -> Bool {
        let next = block.segments.upperBound < segments.count ? segments[block.segments.upperBound] : nil
        // Footnotes are always at the end of the document, but not always at the end of the source.
        return next?.id.block.path.first == block.id.block.path.first
            || blocks.contains { $0.sourceRange.lowerBound >= parsed.sourceRange.upperBound }
    }

    private func block(_ id: MarkdownBlock.ID) -> MarkdownBlock? {
        // The number of a block is its position, except for footnotes.
        let index = id.path[0]
        var candidates = blocks.indices.contains(index) ? blocks[index ... index] : blocks[...]
        while let block = candidates.first(where: { id.path.starts(with: $0.id.path) }) {
            if block.id == id { return block }
            candidates = block.children[...]
        }
        return nil
    }
}

extension MarkdownSegment {
    /// The first segment of the same code block or table. All others stand for themselves, even within one paragraph.
    var blockStart: ID {
        switch content {
        case .code, .table: ID(block: id.block)
        case .paragraph, .heading, .math, .html, .thematicBreak: id
        }
    }
}

extension CustomBlockKind {
    /// Whether a source that ends with a block contains all of it.
    fileprivate func isClosed(_ source: String) -> Bool {
        switch self {
        case .codeBlock:
            let lines = source.utf8.split { "\r\n".utf8.contains($0) }.map { $0.drop { " \t>".utf8.contains($0) } }
            guard lines.count > 1, let character = lines[0].first, "`~".utf8.contains(character) else { return false }
            let opening = lines[0].prefix { $0 == character }
            let closing = lines[lines.count - 1].prefix { $0 == character }
            return closing.count >= opening.count
        case .math: return ["$$", "\\]"].contains { source.hasSuffix($0) && source.count > 3 }
        // An image is only shown when its address is complete.
        case .image: return true
        // Another row can follow.
        case .table: return false
        case .html:
            // Most HTML ends at an empty line, so another line can follow.
            guard let end = Self.htmlEnds(of: source) else { return false }
            return end.contains { source.range(of: $0, options: .caseInsensitive) != nil }
        }
    }

    /// The texts that end a block of HTML, whatever is in it, or `nil` if it ends at an empty line.
    private static func htmlEnds(of source: String) -> [String]? {
        let start = source.drop { $0 == " " }
        if start.hasPrefix("<!--") { return ["-->"] }
        if start.hasPrefix("<?") { return ["?>"] }
        if start.hasPrefix("<![CDATA[") { return ["]]>"] }
        if start.hasPrefix("<!") { return [">"] }
        let isRaw = start.prefixMatch(of: /<(script|pre|style|textarea)[\s>]/.ignoresCase()) != nil
        return isRaw ? ["</script>", "</pre>", "</style>", "</textarea>"] : nil
    }
}
