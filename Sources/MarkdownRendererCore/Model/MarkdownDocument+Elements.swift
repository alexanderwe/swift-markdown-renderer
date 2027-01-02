package import Foundation

/// A link or an image, together with its place in the text.
package struct MarkdownElement: Sendable, Hashable {
    package enum Content: Sendable, Hashable {
        case link(MarkdownLink)
        case image(MarkdownImage)
    }

    // MARK: - Public Properties
    package let content: Content
    /// The position in ``MarkdownDocument/text``, in UTF-16 code units. An image is a single character.
    package let range: NSRange
    /// The link around an image, or the link itself.
    package let link: MarkdownLink?
    /// Whether this is an image with text next to it. It is then only as high as a line.
    package let isInlineImage: Bool
}

extension MarkdownDocument {
    // MARK: - Public Properties
    /// All links and images in reading order. A link comes before the images in it.
    package var elements: [MarkdownElement] {
        segments.flatMap { segment in
            var finder = ElementFinder(range: segment.textRange, position: segment.textRange.location)
            finder.visit(segment.content)
            return finder.elements
        }
    }

    // MARK: - Methods
    /// The link that contains a character, with the range of its whole text.
    ///
    /// - Parameter offset: The position in ``text``, in UTF-16 code units.
    package func link(at offset: Int) -> MarkdownElement? {
        elements(in: NSRange(location: offset, length: 1)).first { if case .link = $0.content { true } else { false } }
    }

    /// The image at a position.
    ///
    /// - Parameter offset: The position in ``text``, in UTF-16 code units.
    package func image(at offset: Int) -> MarkdownElement? {
        elements(in: NSRange(location: offset, length: 1)).first { if case .image = $0.content { true } else { false } }
    }

    /// The only image in a part of a segment, or `nil` if there is none or several. Images in links do not count.
    ///
    /// - Parameter range: The position in ``text``, in UTF-16 code units.
    package func onlyImage(in range: NSRange) -> MarkdownElement? {
        let images = elements(in: range).filter { if case .image = $0.content { $0.link == nil } else { false } }
        return images.count == 1 ? images[0] : nil
    }

    /// The elements in a part of a segment.
    private func elements(in range: NSRange) -> [MarkdownElement] {
        let offset = range.location
        var (start, end) = (0, segments.count)
        while start < end {
            let middle = (start + end) / 2
            if NSMaxRange(segments[middle].textRange) <= offset { start = middle + 1 } else { end = middle }
        }
        guard segments.indices.contains(start), NSLocationInRange(offset, segments[start].textRange) else { return [] }
        var finder = ElementFinder(range: range, position: segments[start].textRange.location)
        finder.visit(segments[start].content)
        return finder.elements
    }
}

/// Goes through the text of a segment once, until it reaches the end of a range.
private struct ElementFinder {
    // MARK: - Public Properties
    let range: NSRange
    /// Where the next element begins.
    var position: Int
    private(set) var elements: [MarkdownElement] = []

    // MARK: - Private Properties
    /// Whether the images in the current paragraph or cell have no text next to them. In a heading, they always are as high as a
    /// line.
    private var hasOnlyImages = false
    private var isAtEnd: Bool { position - range.location >= range.length }

    // MARK: - Initializers
    init(range: NSRange, position: Int) {
        self.range = range
        self.position = position
    }

    // MARK: - Methods
    mutating func visit(_ content: MarkdownSegment.Content) {
        switch content {
        case let .paragraph(inlines):
            hasOnlyImages = inlines.containsOnlyImages
            visit(inlines, in: nil)
        case let .heading(_, inlines):
            visit(inlines, in: nil)
        case let .table(chunk):
            for cell in chunk.rows.joined() where !isAtEnd {
                hasOnlyImages = cell.containsOnlyImages
                visit(cell, in: nil)
                // Tabs separate the cells of a row, and line breaks the rows.
                position += 1
            }
        case .code, .math, .html, .thematicBreak:
            break
        }
    }

    private mutating func visit(_ inlines: [MarkdownInline], in link: MarkdownLink?) {
        for inline in inlines where !isAtEnd {
            switch inline {
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children):
                visit(children, in: link)
            case let .link(link):
                let linkRange = NSRange(location: position, length: link.content.renderedText.utf16.count)
                add(.link(link), range: linkRange, link: link)
                visit(link.content, in: link)
                position = NSMaxRange(linkRange)
            case let .image(image):
                add(.image(image), range: NSRange(location: position, length: 1), link: link)
                position += 1
            case .text, .code, .keyboardInput, .html, .math, .displayMath, .footnoteReference, .softBreak, .lineBreak:
                position += inline.renderedText.utf16.count
            }
        }
    }

    private mutating func add(_ content: MarkdownElement.Content, range elementRange: NSRange, link: MarkdownLink?) {
        guard NSIntersectionRange(elementRange, range).length > 0 else { return }
        let isInlineImage = if case .image = content { !hasOnlyImages } else { false }
        elements.append(MarkdownElement(content: content, range: elementRange, link: link, isInlineImage: isInlineImage))
    }
}

extension [MarkdownInline] {
    /// Whether there are images and no text around them.
    package var containsOnlyImages: Bool {
        var hasImage = false
        for inline in self {
            switch inline {
            case .image: hasImage = true
            case .softBreak, .lineBreak: break
            case let .text(text) where text.allSatisfy(\.isWhitespace): break
            case let .link(link) where link.content.containsOnlyImages: hasImage = true
            case let .emphasis(children) where children.containsOnlyImages: hasImage = true
            case let .strong(children) where children.containsOnlyImages: hasImage = true
            default: return false
            }
        }
        return hasImage
    }
}
