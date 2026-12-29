/// Parses a Markdown source that arrives piece by piece.
///
/// Only the blocks at the end that may still change are parsed again when text is appended, so the effort does not depend on
/// the length of the whole document:
///
/// ```swift
/// var parser = MarkdownIncrementalParser()
/// for try await token in response {
///     parser.append(token)
///     show(parser.provisionalDocument)
/// }
/// parser.finish()
/// show(parser.document)
/// ```
///
/// The parser is a value without any connection to a thread. Use it off the main actor for long documents.
public struct MarkdownIncrementalParser: Sendable {
    // MARK: - Public Properties
    public let options: MarkdownParsingOptions

    /// The text received so far.
    public private(set) var source = ""

    /// Whether ``finish()`` was called after the last piece.
    public private(set) var isFinished = false

    private(set) var finished = FinishedPart()

    /// The document for the text received so far.
    ///
    /// This always equals ``MarkdownDocument/init(parsing:options:)`` with ``source``.
    public var document: MarkdownDocument {
        finished.document(source: source, options: options, appending: tail)
    }

    /// The document to show while text is still being received.
    ///
    /// Markup that is not closed yet, for example `**bold`, is shown as if it were closed. Otherwise the text would first appear
    /// with its syntax and jump as soon as the rest arrives. Equals ``document`` after ``finish()``.
    public var provisionalDocument: MarkdownDocument {
        guard !isFinished else { return document }
        var document = closedDocument
        document.isProvisional = true
        return document
    }

    // MARK: - Private Properties
    private var tail = ParsedFragment()

    /// The document with all markup closed.
    private var closedDocument: MarkdownDocument {
        let tail = source.utf8.withContiguousStorageIfAvailable { utf8 in
            ProvisionalClosing.parse(
                UnsafeBufferPointer(rebasing: utf8[finished.context.offset...]),
                after: finished.context,
                documentLength: utf8.count,
                options: options,
            )
        }
        guard let tail = tail ?? nil else { return document }
        return finished.document(source: source, options: options, appending: tail)
    }

    // MARK: - Initializers
    public init(options: MarkdownParsingOptions = MarkdownParsingOptions()) {
        self.options = options
    }

    // MARK: - Methods
    /// Appends the next piece of the source. It may end anywhere, even within a word or a line ending.
    public mutating func append(_ chunk: String) {
        guard !chunk.isEmpty else { return }
        isFinished = false

        // Taking the source out keeps its storage unique, so that appending to it does not copy it.
        var source = ""
        swap(&source, &self.source)
        source += chunk
        source.withUTF8 { update($0) }
        self.source = source
    }

    /// Marks the source as complete, so nothing has to be closed provisionally anymore.
    public mutating func finish() {
        isFinished = true
    }

    private mutating func update(_ source: UnsafeBufferPointer<UInt8>) {
        var parsed = parseTail(of: source)
        if finished.mayContainReferences, parsed.references != finished.expectedReferences {
            // A definition refers to text that was finished before.
            finished = FinishedPart()
            parsed = parseTail(of: source)
        }
        guard finished.canExpandLinks(of: parsed, documentLength: source.count) else {
            finished = FinishedPart()
            tail = parseTail(of: source).fragment
            return
        }
        finished.expectedReferences = parsed.references
        tail = parsed.fragment
        if let index = parsed.indexOfFirstUnfinishedBlock(after: finished.context, options: options) {
            finishBlocks(before: index, of: parsed)
        }
    }

    private mutating func parseTail(of source: UnsafeBufferPointer<UInt8>) -> ParsedTail {
        finished.context.skipByteOrderMark(in: source)
        return ParsedTail(
            UnsafeBufferPointer(rebasing: source[finished.context.offset...]),
            after: finished.context,
            documentLength: source.count,
            options: options,
        )
    }

    private mutating func finishBlocks(before index: Int, of parsed: ParsedTail) {
        let mark = tail.marks[index]
        let length = mark.lineStart - finished.context.offset
        let finishedFootnotes = tail.footnotes.prefix { $0.sourceRange.lowerBound < mark.lineStart }

        finished.append(tail.blocks[..<index])
        finished.context.offset = mark.lineStart
        finished.context.footnotes += finishedFootnotes
        finished.context.footnoteNumbers = tail.footnoteNumbers.filter { $0.value <= mark.footnoteCount }
        finished.context.linkSize += mark.linkSize
        parsed.bytes.withUnsafeBufferPointer { bytes in
            let part = UnsafeBufferPointer(rebasing: bytes[..<length])
            finished.mayContainReferences = finished.mayContainReferences || part.contains(UInt8(ascii: "["))
            guard !parsed.references.links.isEmpty else { return }
            finished.context.linkDefinitions += BlockParser.linkDefinitions(in: part, options: options)
            finished.expectedReferences.links = BlockParser.linkDefinitions(
                in: UnsafeBufferPointer(rebasing: bytes[length...]),
                options: options,
            )
        }
        finished.expectedReferences.footnotes.removeFirst(finishedFootnotes.count)

        tail.blocks.removeFirst(index)
        tail.marks.removeFirst(index)
        tail.footnotes.removeFirst(finishedFootnotes.count)
    }
}

/// The definitions other parts of a document can refer to.
struct References: Sendable, Equatable {
    var links: [LinkDefinition] = []
    var footnotes: [String] = []
}

/// The beginning of a document, which does not change anymore when text is appended.
struct FinishedPart: Sendable {
    // MARK: - Public Properties
    var context = FinishedContext()
    /// Whether the meaning of the blocks can depend on definitions.
    var mayContainReferences = false
    /// The definitions behind this part that were known when its blocks were parsed.
    var expectedReferences = References()

    // MARK: - Private Properties
    private var blocks: [MarkdownBlock] = []
    private var flattened = SegmentBuilder()

    // MARK: - Methods
    mutating func append(_ blocks: some Collection<MarkdownBlock>) {
        self.blocks += blocks
        flattened.append(blocks)
        context.blockCount += blocks.count
    }

    /// Whether cmark expands all links in the whole document.
    ///
    /// It stops once the destinations of reference links are longer than the document, which protects against hostile input.
    /// Where this happens depends on everything that comes before, so such a document cannot be parsed in parts.
    func canExpandLinks(of parsed: ParsedTail, documentLength: Int) -> Bool {
        let definitions = context.linkDefinitions + parsed.references.links
        guard let largest = definitions.map(\.size).max() else { return true }
        return context.linkSize + parsed.fragment.linkSize + largest <= max(100_000, documentLength)
    }

    func document(source: String, options: MarkdownParsingOptions, appending tail: ParsedFragment) -> MarkdownDocument {
        let footnotes = (context.footnotes + tail.footnotes)
            .compactMap { footnote in
                tail.footnoteNumbers[footnote.label].map { number in
                    MarkdownFootnote(number: number, label: footnote.label, blocks: footnote.blocks)
                }.map { (footnote, $0) }
            }
            .sorted { $0.1.number < $1.1.number }
            .map { MarkdownBlock(id: $0.id, kind: .footnote($1), sourceRange: $0.sourceRange) }
        var flattened = flattened
        flattened.append(tail.blocks)
        flattened.append(footnotes)
        return MarkdownDocument(
            source: source,
            options: options,
            blocks: blocks + tail.blocks + footnotes,
            flattened: flattened,
        )
    }
}

extension FinishedContext {
    /// A byte order mark is not part of the text.
    mutating func skipByteOrderMark(in source: UnsafeBufferPointer<UInt8>) {
        let byteOrderMark = "\u{FEFF}".utf8
        if offset == 0, source.starts(with: byteOrderMark) {
            offset = byteOrderMark.count
        }
    }
}

/// The part of a source behind the finished blocks.
struct ParsedTail {
    // MARK: - Public Properties
    /// The source with everything hidden that cmark must not interpret.
    let bytes: [UInt8]
    let fragment: ParsedFragment
    let references: References

    // MARK: - Private Properties
    private let scan: MathScanner.Result

    // MARK: - Initializers
    init(
        _ source: UnsafeBufferPointer<UInt8>,
        after context: FinishedContext,
        documentLength: Int,
        options: MarkdownParsingOptions,
    ) {
        let masked = SourceMask.mask(source) ?? Array(source)
        let scan = masked.withUnsafeBufferPointer { MathScanner.scan($0, options: options) }
        let bytes = scan.masked ?? masked
        let (fragment, links) = bytes.withUnsafeBufferPointer { bytes in
            (
                BlockParser.parse(bytes, after: context, documentLength: documentLength, options: options),
                BlockParser.linkDefinitions(in: bytes, options: options),
            )
        }
        self.bytes = bytes
        self.fragment = fragment
        self.references = References(links: links, footnotes: fragment.footnotes.map(\.label))
        self.scan = scan
    }

    // MARK: - Methods
    /// Returns the last block that parses the same without the blocks in front of it, or `nil` if there is only the first one.
    ///
    /// All blocks before it are finished:
    /// - A complete line that begins a new top-level block closes everything before it, whatever follows.
    /// - No formula or code span before it can still be closed behind it.
    func indexOfFirstUnfinishedBlock(after context: FinishedContext, options: MarkdownParsingOptions) -> Int? {
        let lastLineStart = bytes.lastIndex { $0 == UInt8(ascii: "\n") || $0 == UInt8(ascii: "\r") }.map { $0 + 1 } ?? 0
        return fragment.marks.indices.dropFirst().last { index in
            let mark = fragment.marks[index]
            let start = mark.lineStart - context.offset
            guard mark.isSelfContained, start < lastLineStart else { return false }
            return !options.parsesMath || start <= scan.firstUndecided && scan.isIndependent(start)
        }
    }
}

extension MathScanner.Result {
    func isIndependent(_ line: Int) -> Bool {
        var range = independentLines[...]
        while let middle = range.indices.dropFirst(range.count / 2).first {
            if range[middle] == line { return true }
            range = range[middle] < line ? range[(middle + 1)...] : range[..<middle]
        }
        return false
    }
}

extension BlockParser {
    /// Parses a complete source.
    static func parseDocument(
        _ source: String,
        options: MarkdownParsingOptions,
        textRunRecorder: TextRunRecorder? = nil,
    ) -> ParsedFragment {
        var source = source
        return source.withUTF8 { utf8 in
            var context = FinishedContext()
            context.skipByteOrderMark(in: utf8)
            let text = UnsafeBufferPointer(rebasing: utf8[context.offset...])

            // Most documents contain nothing to hide and are parsed without a copy.
            var masked = SourceMask.mask(text)
            if options.parsesMath, MathScanner.mayContainFormulas(text) {
                let scanned = (masked ?? Array(text)).withUnsafeBufferPointer { MathScanner.scan($0, options: options).masked }
                masked = scanned ?? masked
            }
            func parse(_ bytes: UnsafeBufferPointer<UInt8>) -> ParsedFragment {
                BlockParser.parse(
                    bytes,
                    after: context,
                    documentLength: utf8.count,
                    options: options,
                    textRunRecorder: textRunRecorder,
                )
            }
            return masked?.withUnsafeBufferPointer(parse) ?? parse(text)
        }
    }
}
