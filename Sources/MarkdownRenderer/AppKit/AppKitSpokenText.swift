#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import Foundation
import MarkdownRendererCore

/// The text of a segment as assistive technologies read it.
///
/// It contains the marker of a list item and the alternative text of images, which are not a part of the rendered text.
/// Therefore, it remembers where each piece comes from.
struct SpokenText: Equatable {
    private struct Piece: Equatable {
        let spoken: NSRange
        /// The range relative to the beginning of the segment.
        let rendered: NSRange
    }

    // MARK: - Public Properties
    private(set) var string = ""
    /// The links with their range relative to the beginning of the segment.
    private(set) var links: [UnitLink] = []

    // MARK: - Private Properties
    private var pieces: [Piece] = []
    private var length = 0
    private var renderedLength = 0

    // MARK: - Initializers
    init(_ segment: MarkdownSegment, isQuoteStart: Bool) {
        append(Self.prefix(of: segment, isQuoteStart: isQuoteStart), insteadOf: "")
        switch segment.content {
        case let .paragraph(inlines), let .heading(_, inlines): append(inlines)
        case let .code(chunk):
            if chunk.isFirst {
                append(chunk.spokenTitle + "\n", insteadOf: "")
            }
            append(chunk.code)
        case let .math(latex): append(latex, insteadOf: MarkdownInline.attachmentCharacter)
        case let .html(html): append(html)
        // The cells of a table have elements of their own.
        case .table, .thematicBreak: break
        }
    }

    // MARK: - Methods
    /// What is read before the text: the beginning of a quote and the marker of a list item.
    static func prefix(of segment: MarkdownSegment, isQuoteStart: Bool) -> String {
        let marker = segment.accessibilityItem.marker?.spokenPrefix ?? ""
        return isQuoteStart ? String(localized: "Quote", bundle: .module) + ", " + marker : marker
    }

    // MARK: Conversion
    /// The part of the segment on screen for a part of the spoken text.
    func renderedRange(for range: NSRange) -> NSRange {
        convert(range, from: \.spoken, to: \.rendered)
    }

    /// The part of the spoken text for a range relative to the beginning of the segment.
    func spokenRange(for range: NSRange) -> NSRange {
        convert(range, from: \.rendered, to: \.spoken)
    }

    private func convert(
        _ range: NSRange,
        from source: KeyPath<Piece, NSRange>,
        to target: KeyPath<Piece, NSRange>,
    ) -> NSRange {
        let start = convert(range.location, isEnd: false, from: source, to: target)
        guard range.length > 0 else { return NSRange(location: start, length: 0) }
        let end = convert(NSMaxRange(range), isEnd: true, from: source, to: target)
        return NSRange(location: start, length: max(0, end - start))
    }

    /// A piece without an equal counterpart can only be converted as a whole.
    private func convert(
        _ offset: Int,
        isEnd: Bool,
        from source: KeyPath<Piece, NSRange>,
        to target: KeyPath<Piece, NSRange>,
    ) -> Int {
        let index = pieces.partitioningIndex { piece in
            isEnd ? NSMaxRange(piece[keyPath: source]) >= offset : NSMaxRange(piece[keyPath: source]) > offset
        }
        guard index < pieces.count else { return pieces.last.map { NSMaxRange($0[keyPath: target]) } ?? 0 }
        let (original, converted) = (pieces[index][keyPath: source], pieces[index][keyPath: target])
        guard original.length == converted.length else { return isEnd ? NSMaxRange(converted) : converted.location }
        return converted.location + max(0, offset - original.location)
    }

    // MARK: Creation
    private mutating func append(_ text: String) {
        append(text, insteadOf: text)
    }

    private mutating func append(_ text: String, insteadOf renderedText: String) {
        guard !text.isEmpty || !renderedText.isEmpty else { return }
        let piece = Piece(
            spoken: NSRange(location: length, length: text.utf16.count),
            rendered: NSRange(location: renderedLength, length: renderedText.utf16.count),
        )
        pieces.append(piece)
        string += text
        length += piece.spoken.length
        renderedLength += piece.rendered.length
    }

    private mutating func append(_ inlines: [MarkdownInline]) {
        for inline in inlines {
            switch inline {
            case let .emphasis(children), let .strong(children), let .strikethrough(children), let .underline(children),
                 let .subscript(children), let .superscript(children):
                append(children)
            case let .link(link):
                let start = renderedLength
                if link.content.containsOnlyImages {
                    append([inline].spokenText, insteadOf: inline.renderedText)
                } else {
                    append(link.content)
                }
                let range = NSRange(location: start, length: renderedLength - start)
                links.append(UnitLink(destination: link.destination, range: range))
            case .image, .math, .displayMath, .lineBreak:
                append([inline].spokenText, insteadOf: inline.renderedText)
            case .text, .code, .keyboardInput, .html, .footnoteReference, .softBreak:
                append(inline.renderedText)
            }
        }
    }
}

extension MarkdownSegment.Marker {
    fileprivate var spokenPrefix: String {
        switch self {
        case .bullet: "• "
        case let .number(number): "\(number). "
        case .checkbox(.checked): String(localized: "Checked", bundle: .module) + ", "
        case .checkbox(.unchecked): String(localized: "Not checked", bundle: .module) + ", "
        }
    }
}
#endif
