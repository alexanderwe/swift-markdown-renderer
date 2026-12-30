public import Foundation

extension MarkdownDocument {
    /// Finds the source of a part of the rendered text, for example to quote the Markdown of a selection.
    ///
    /// Within plain text and code, the result is exact to the character. Elements that are not rendered as they are written, such
    /// as images, formulas and escaped characters, are only included as a whole. If the position of a text cannot be determined,
    /// the result covers its paragraph or table cell. If the document was created before all text was received, it can cover the
    /// whole block. Syntax at the edges, such as the asterisks around a selected bold word, is not included.
    ///
    /// The source is parsed again for this, so call it on demand and not for every frame.
    ///
    /// - Parameter range: A range in ``text``, in UTF-16 code units.
    /// - Returns: UTF-8 offsets in ``source``.
    public func sourceRange(forTextRange range: NSRange) -> Range<Int> {
        SourceMap(self).sourceRange(for: range.location ..< NSMaxRange(range))
    }

    /// Finds the rendered text for a part of the source.
    ///
    /// The result is as exact as described for ``sourceRange(forTextRange:)`` and has a length of 0 if the range only contains
    /// syntax. Footnotes are rendered at the end of the document. A range that contains a footnote as well as other text
    /// therefore also covers everything in between.
    ///
    /// The source is parsed again for this, so call it on demand and not for every frame.
    ///
    /// - Parameter range: UTF-8 offsets in ``source``.
    /// - Returns: A range in ``text``, in UTF-16 code units.
    public func textRange(forSourceRange range: Range<Int>) -> NSRange {
        let range = SourceMap(self).textRange(for: range)
        return NSRange(location: range.lowerBound, length: range.count)
    }
}

/// Relates the rendered text of a document to its source.
struct SourceMap {
    typealias Run = TextRunRecorder.Run

    // MARK: - Public Properties
    /// All runs in the order of the rendered text, with ranges in the whole text.
    let runs: [Run]

    // MARK: - Private Properties
    private let document: MarkdownDocument

    // MARK: - Initializers
    init(_ document: MarkdownDocument) {
        self.document = document
        let recorder = TextRunRecorder()
        let fragment = BlockParser.parseDocument(document.source, options: document.options, textRunRecorder: recorder)
        let parsed = FinishedPart().document(source: document.source, options: document.options, appending: fragment)

        // The blocks can differ if markup was closed provisionally.
        let differentBlocks = Set(zip(document.blocks, parsed.blocks).filter { $0 != $1 }.map(\.0.id))
            .union(document.blocks.dropFirst(parsed.blocks.count).map(\.id))
        let sourceRanges = Self.sourceRanges(of: document.blocks)

        var runs: [Run] = []
        for segment in document.segments {
            let start = segment.textRange.location
            if !differentBlocks.contains(segment.id.block.topLevel), let recorded = recorder.runs[segment.id.block] {
                // The runs of a block cover all of its segments.
                guard segment.id.part == 0 else { continue }
                runs += recorded.map { run in
                    Run(
                        text: start + run.text.lowerBound ..< start + run.text.upperBound,
                        source: run.source,
                        isVerbatim: run.isVerbatim,
                    )
                }
            } else {
                let source = sourceRanges[segment.id.block] ?? sourceRanges[segment.id.block.topLevel] ?? 0 ..< 0
                runs.append(Run(text: start ..< NSMaxRange(segment.textRange), source: source, isVerbatim: false))
            }
        }
        self.runs = runs
    }

    // MARK: - Methods
    private static func sourceRanges(of blocks: [MarkdownBlock]) -> [MarkdownBlock.ID: Range<Int>] {
        blocks.reduce(into: [:]) { result, block in
            result[block.id] = block.sourceRange
            result.merge(sourceRanges(of: block.children)) { first, _ in first }
        }
    }

    func sourceRange(for range: Range<Int>) -> Range<Int> {
        let overlapping = runs.filter { $0.text.overlaps(range) || (range.isEmpty && $0.text.contains(range.lowerBound)) }
        guard let first = overlapping.first, let last = overlapping.last else {
            // The range is behind a text or only consists of the space between two of them.
            let previous = runs.last { $0.text.upperBound <= range.lowerBound }
            let position = previous?.source.upperBound ?? runs.first?.source.lowerBound ?? 0
            return position ..< position
        }
        let lower = first.isVerbatim
            ? sourceOffset(in: first, text: max(range.lowerBound, first.text.lowerBound))
            : first.source.lowerBound
        let upper = last.isVerbatim
            ? sourceOffset(in: last, text: min(range.upperBound, last.text.upperBound), roundsUp: true)
            : range.isEmpty ? lower : last.source.upperBound
        return lower ..< max(lower, upper)
    }

    func textRange(for range: Range<Int>) -> Range<Int> {
        let overlapping = runs.filter { $0.source.overlaps(range) || (range.isEmpty && $0.source.contains(range.lowerBound)) }
        guard let first = overlapping.first else {
            let next = runs.first { $0.source.lowerBound >= range.upperBound }
            let position = next?.text.lowerBound ?? runs.last?.text.upperBound ?? 0
            return position ..< position
        }
        var lower = first.text.lowerBound
        var upper = lower
        for (index, run) in overlapping.enumerated() {
            let start = run.isVerbatim ? textOffset(in: run, source: max(range.lowerBound, run.source.lowerBound)) : run.text
                .lowerBound
            let end = run.isVerbatim
                ? textOffset(in: run, source: min(range.upperBound, run.source.upperBound), roundsUp: true)
                : range.isEmpty ? start : run.text.upperBound
            lower = index == 0 ? start : min(lower, start)
            upper = max(upper, end)
        }
        return lower ..< max(lower, upper)
    }

    // MARK: Offsets in verbatim text
    /// Converts an offset within a run. An offset in the middle of a character moves to its beginning or end.
    private func sourceOffset(in run: Run, text offset: Int, roundsUp: Bool = false) -> Int {
        var textOffset = run.text.lowerBound
        var sourceOffset = run.source.lowerBound
        for scalar in scalars(of: run) where textOffset < offset {
            textOffset += scalar.utf16.count
            guard textOffset <= offset || roundsUp else { break }
            sourceOffset += scalar.utf8.count
        }
        return sourceOffset
    }

    private func textOffset(in run: Run, source offset: Int, roundsUp: Bool = false) -> Int {
        var textOffset = run.text.lowerBound
        var sourceOffset = run.source.lowerBound
        for scalar in scalars(of: run) where sourceOffset < offset {
            sourceOffset += scalar.utf8.count
            guard sourceOffset <= offset || roundsUp else { break }
            textOffset += scalar.utf16.count
        }
        return textOffset
    }

    private func scalars(of run: Run) -> Substring.UnicodeScalarView {
        let utf8 = document.source.utf8
        let start = utf8.index(utf8.startIndex, offsetBy: run.source.lowerBound)
        return document.source[start ..< utf8.index(start, offsetBy: run.source.count)].unicodeScalars
    }
}

extension MarkdownBlock.ID {
    fileprivate var topLevel: MarkdownBlock.ID { MarkdownBlock.ID(path: [path[0]]) }
}

extension MarkdownBlock {
    /// The blocks directly inside of this one.
    package var children: [MarkdownBlock] {
        switch kind {
        case let .blockQuote(blocks): blocks
        case let .list(list): list.items.flatMap(\.blocks)
        case let .footnote(footnote): footnote.blocks
        case .paragraph, .heading, .codeBlock, .table, .math, .html, .thematicBreak: []
        }
    }
}
