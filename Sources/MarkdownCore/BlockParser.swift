internal import cmark_gfm
internal import cmark_gfm_extensions

/// The blocks of a source, or of the last part of a source whose beginning was parsed before.
struct ParsedFragment: Sendable {
    /// What has to be known about the source in front of a block to continue parsing there.
    struct Mark: Sendable {
        /// The offset of the line in which the block begins.
        let lineStart: Int
        /// Whether parsing the source from `lineStart` on gives the same block.
        let isSelfContained: Bool
        /// The number of different footnotes that are referenced before the block.
        let footnoteCount: Int
        /// The ``ParsedFragment/linkSize`` before the block.
        let linkSize: Int
    }

    /// The blocks without the footnotes.
    var blocks: [MarkdownBlock] = []
    /// One mark for every block.
    var marks: [Mark] = []
    var footnotes: [FootnoteDefinition] = []
    /// The numbers of all footnotes that are referenced up to the end of this fragment.
    var footnoteNumbers: [String: Int] = [:]
    /// The combined length of all link destinations and titles.
    var linkSize = 0
}

/// A footnote whose number depends on the references to it.
struct FootnoteDefinition: Sendable, Hashable {
    let id: MarkdownBlock.ID
    let label: String
    let blocks: [MarkdownBlock]
    let sourceRange: Range<Int>
}

/// A definition such as `[label]: destination "title"`.
struct LinkDefinition: Sendable, Hashable {
    let label: [UInt8]
    let destination: [UInt8]
    let title: [UInt8]

    var size: Int { destination.count + title.count }
}

/// What the finished part of a source contributes to the parts behind it.
struct FinishedContext: Sendable {
    /// The UTF-8 offset at which the finished part ends.
    var offset = 0
    var blockCount = 0
    var footnotes: [FootnoteDefinition] = []
    var footnoteNumbers: [String: Int] = [:]
    var linkDefinitions: [LinkDefinition] = []
    var linkSize = 0
}

/// Converts a Markdown source into ``MarkdownBlock`` values with cmark.
enum BlockParser {
    // MARK: - Public Properties
    /// Nesting beyond this depth is shown as plain text.
    ///
    /// The source is often untrusted, and walking a deeper tree could overflow the small stack of a background thread.
    static let maximumDepth = 48

    // MARK: - Private Properties
    /// Precedes every source, because cmark ignores a byte order mark in the first line. That is wrong for a source from the
    /// middle of a document.
    private static let firstLine = [UInt8(ascii: "\n")]

    // MARK: - Methods
    /// - Parameters:
    ///   - bytes: The source behind the finished part, as returned by ``SourceMask``.
    ///   - documentLength: The length of the whole source. cmark limits the expansion of link definitions to this size.
    static func parse(
        _ bytes: UnsafeBufferPointer<UInt8>,
        after context: FinishedContext = FinishedContext(),
        documentLength: Int,
        options: MarkdownParsingOptions,
        textRunRecorder: TextRunRecorder? = nil,
    ) -> ParsedFragment {
        let flags = textRunRecorder == nil ? 0 : CMARK_OPT_SOURCEPOS
        guard let parser = makeParser(options: options, flags: flags) else { return ParsedFragment() }
        defer { cmark_parser_free(parser) }
        insert(context.linkDefinitions, into: parser)

        let preamble = preamble(for: bytes, after: context, options: options)
        feed(preamble, to: parser)
        feed(bytes, to: parser)
        parser.pointee.total_size = documentLength
        guard let root = cmark_parser_finish(parser) else { return ParsedFragment() }
        defer { cmark_node_free(root) }

        var converter = TreeConverter(
            source: bytes,
            offset: context.offset,
            documentLength: documentLength,
            preambleLineCount: preamble.count { $0 == UInt8(ascii: "\n") },
            context: context,
            parsesInlineHTML: options.parsesInlineHTML,
            textRunRecorder: textRunRecorder,
        )
        return converter.convert(root)
    }

    private static func makeParser(options: MarkdownParsingOptions, flags: Int32) -> UnsafeMutablePointer<cmark_parser>? {
        cmark_gfm_core_extensions_ensure_registered()
        var flags = flags | CMARK_OPT_UNSAFE | CMARK_OPT_STRIKETHROUGH_DOUBLE_TILDE
        if options.parsesFootnotes {
            flags |= CMARK_OPT_FOOTNOTES
        }
        guard let parser = cmark_parser_new(flags) else { return nil }
        for name in ["table", "strikethrough", "autolink", "tasklist"] {
            if let syntaxExtension = cmark_find_syntax_extension(name) {
                cmark_parser_attach_syntax_extension(parser, syntaxExtension)
            }
        }
        return parser
    }

    private static func feed(_ bytes: some Collection<UInt8>, to parser: UnsafeMutablePointer<cmark_parser>) {
        _ = bytes.withContiguousStorageIfAvailable { buffer in
            buffer.withMemoryRebound(to: CChar.self) { cmark_parser_feed(parser, $0.baseAddress, $0.count) }
        }
    }

    // MARK: Footnotes
    /// Creates the lines that are parsed in front of the source.
    ///
    /// cmark drops footnotes nobody refers to. Referring to all of them in the preamble reveals which definitions exist, which
    /// is important because a reference may follow later. Footnotes that were defined before get an empty definition.
    private static func preamble(
        for bytes: UnsafeBufferPointer<UInt8>,
        after context: FinishedContext,
        options: MarkdownParsingOptions,
    ) -> [UInt8] {
        guard options.parsesFootnotes else { return firstLine }
        var preamble = ""
        for footnote in context.footnotes {
            preamble += "[^\(footnote.label)]: -\n\n"
        }
        var labels = Set<String>()
        for label in context.footnotes.map(\.label) + footnoteLabels(in: bytes) where labels.insert(label).inserted {
            preamble += "[^\(label)]\n\n"
        }
        return firstLine + preamble.utf8
    }

    /// Finds everything that looks like the beginning of a footnote. Whether it really is one is up to cmark.
    private static func footnoteLabels(in bytes: UnsafeBufferPointer<UInt8>) -> [String] {
        guard mayContainDefinitions(bytes) else { return [] }
        var labels: [String] = []
        var index = 0
        while index + 1 < bytes.count {
            guard bytes[index] == UInt8(ascii: "["), bytes[index + 1] == UInt8(ascii: "^") else {
                index += 1
                continue
            }
            let start = index + 2
            index = bytes[start...].firstIndex { $0 == UInt8(ascii: "]") || $0 <= UInt8(ascii: " ") } ?? bytes.count
            if index > start, index + 1 < bytes.count, bytes[index] == UInt8(ascii: "]"), bytes[index + 1] == UInt8(ascii: ":") {
                labels.append(String(decoding: bytes[start ..< index], as: UTF8.self))
            }
        }
        return labels
    }

    // MARK: Link definitions
    /// Whether there may be definitions of links or footnotes. This is a quick check that is true for some code, too.
    static func mayContainDefinitions(_ bytes: UnsafeBufferPointer<UInt8>) -> Bool {
        var previous: UInt8 = 0
        for byte in bytes {
            if byte == UInt8(ascii: ":"), previous == UInt8(ascii: "]") { return true }
            previous = byte
        }
        return false
    }

    /// Returns the link definitions in a source.
    static func linkDefinitions(
        in bytes: UnsafeBufferPointer<UInt8>,
        options: MarkdownParsingOptions,
    ) -> [LinkDefinition] {
        guard mayContainDefinitions(bytes), let parser = makeParser(options: options, flags: 0) else { return [] }
        defer { cmark_parser_free(parser) }
        feed(firstLine, to: parser)
        feed(bytes, to: parser)
        // Definitions are recognized at the end of a paragraph, and blank lines end every paragraph.
        feed("\n\n\n".utf8, to: parser)

        var definitions: [LinkDefinition] = []
        var next = parser.pointee.refmap.pointee.refs
        while let entry = next {
            entry.withMemoryRebound(to: cmark_reference.self, capacity: 1) { reference in
                definitions.append(LinkDefinition(
                    label: Array(UnsafeBufferPointer(start: entry.pointee.label, count: strlen(entry.pointee.label))),
                    destination: Array(reference.pointee.url.bytes),
                    title: Array(reference.pointee.title.bytes),
                ))
            }
            next = entry.pointee.next
        }
        return definitions.reversed()
    }

    /// Makes definitions known to a parser without parsing them again.
    private static func insert(_ definitions: [LinkDefinition], into parser: UnsafeMutablePointer<cmark_parser>) {
        guard let map = parser.pointee.refmap, let memory = map.pointee.mem else { return }

        // The map frees its content with the allocator of the parser, so everything has to be allocated by it.
        func copy(_ bytes: [UInt8]) -> UnsafeMutablePointer<UInt8>? {
            let result = memory.pointee.calloc(bytes.count + 1, 1)?.assumingMemoryBound(to: UInt8.self)
            result?.update(from: bytes, count: bytes.count)
            return result
        }

        for definition in definitions {
            guard let reference = memory.pointee.calloc(1, MemoryLayout<cmark_reference>.stride)?
                .bindMemory(to: cmark_reference.self, capacity: 1)
            else { return }
            reference.pointee.url = cmark_chunk(
                data: copy(definition.destination),
                len: bufsize_t(definition.destination.count),
                alloc: 1,
            )
            reference.pointee.title = cmark_chunk(
                data: copy(definition.title),
                len: bufsize_t(definition.title.count),
                alloc: 1,
            )
            reference.pointee.entry = cmark_map_entry(
                next: map.pointee.refs,
                label: copy(definition.label),
                age: map.pointee.size,
                size: definition.size,
            )
            map.pointee.refs = UnsafeMutableRawPointer(reference).assumingMemoryBound(to: cmark_map_entry.self)
            map.pointee.size += 1
        }
    }
}

extension cmark_chunk {
    var bytes: UnsafeBufferPointer<UInt8> {
        UnsafeBufferPointer(start: data, count: Int(len))
    }
}
