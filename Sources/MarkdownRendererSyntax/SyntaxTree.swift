import MarkdownRendererTreeSitter

/// The structure of some code.
///
/// `@unchecked Sendable`: Nothing changes after the initializer. Tree-sitter only reads the tree, and counts the references to
/// parts that a later version uses again with atomic operations.
package final class SyntaxTree: @unchecked Sendable {
    // MARK: - Public Properties
    package let language: SyntaxLanguage
    /// The code in UTF-16, because this is what ranges of text are counted in. Tree-sitter counts bytes instead.
    package let code: [UInt16]

    // MARK: - Private Properties
    private let pointer: OpaquePointer

    // MARK: - Initializers
    /// Parses code, even if it is incomplete or contains mistakes.
    ///
    /// - Parameters:
    ///   - previous: The tree of a previous version of the code. Everything before the first difference is used again.
    ///   - isCancelled: Called again and again. Ends the work if it returns `true`.
    /// - Returns: `nil` if the work was cancelled.
    package convenience init?(
        _ code: String,
        language: SyntaxLanguage,
        previous: SyntaxTree? = nil,
        isCancelled: () -> Bool,
    ) {
        self.init(Array(code.utf16), language: language, previous: previous, isCancelled: isCancelled)
    }

    private init?(_ code: [UInt16], language: SyntaxLanguage, previous: SyntaxTree?, isCancelled: () -> Bool) {
        let previous = previous?.language == language ? previous : nil
        let edited = previous?.edited(for: code)
        defer { markdown_ts_tree_delete(edited) }

        let parser = markdown_ts_parser_new()
        defer { markdown_ts_parser_delete(parser) }
        guard markdown_ts_parser_set_language(parser, language.parser) else { return nil }
        var wasCancelled = false
        let pointer = code.withUnsafeBytes { bytes in
            withoutActuallyEscaping(isCancelled) { isCancelled in
                var source = Source(bytes: bytes, cancellation: Cancellation(isCancelled: isCancelled))
                defer { wasCancelled = source.cancellation.wasRequested }
                return withUnsafeMutablePointer(to: &source) { source in
                    let input = TSInput(payload: source, read: Source.read, encoding: TSInputEncodingUTF16LE, decode: nil)
                    let options = TSParseOptions(payload: source) { state in
                        state?.pointee.payload.assumingMemoryBound(to: Source.self).pointee.cancellation.check() ?? false
                    }
                    return markdown_ts_parser_parse_with_options(parser, edited, input, options)
                }
            }
        }
        guard let pointer else { return nil }
        guard !wasCancelled else {
            markdown_ts_tree_delete(pointer)
            return nil
        }
        self.language = language
        self.code = code
        self.pointer = pointer
    }

    deinit {
        markdown_ts_tree_delete(pointer)
    }

    // MARK: - Methods
    /// Returns a copy that knows what is different in the new code.
    private func edited(for newCode: [UInt16]) -> OpaquePointer? {
        let start = zip(code, newCode).prefix { $0 == $1 }.count
        var edit = TSInputEdit(
            start_byte: UInt32(start * 2),
            old_end_byte: UInt32(code.count * 2),
            new_end_byte: UInt32(newCode.count * 2),
            start_point: code[..<start].endPoint,
            old_end_point: code[...].endPoint,
            new_end_point: newCode[...].endPoint,
        )
        let copy = markdown_ts_tree_copy(pointer)
        markdown_ts_tree_edit(copy, &edit)
        return copy
    }

    // MARK: Tokens
    /// Finds everything with a meaning, in the order of the code and without overlaps.
    ///
    /// - Returns: `nil` if the work was cancelled.
    package func tokens(isCancelled: () -> Bool) throws(SyntaxQueryError) -> [SyntaxToken]? {
        let tree = try completed(isCancelled: isCancelled) ?? self
        guard var parts = try tree.parts(in: 0 ..< code.count, isCancelled: isCancelled) else { return nil }
        parts.sort()
        var list = SyntaxTokenList(length: code.count)
        for part in parts {
            switch part.capture {
            case let .token(kind): list.append(part.range, kind: kind)
            case .plain: list.append(part.range, kind: nil)
            case let .embedded(language):
                list.append(part.range, kind: nil)
                let range = part.range.clamped(to: 0 ..< code.count)
                guard let tree = SyntaxTree(Array(code[range]), language: language, previous: nil, isCancelled: isCancelled),
                      let tokens = try tree.tokens(isCancelled: isCancelled)
                else { return nil }
                for token in tokens {
                    let start = range.lowerBound + token.range.lowerBound
                    list.append(start ..< start + token.range.count, kind: token.kind)
                }
            }
        }
        list.finish()
        return list.tokens
    }

    /// Returns the tree of the code with the end of the string or comment that the code ends in, if there is one.
    ///
    /// A parser does not recognize an open string. It would only get its color when the last character arrives, and until then
    /// the words in it would look like code.
    private func completed(isCancelled: () -> Bool) throws(SyntaxQueryError) -> SyntaxTree? {
        guard !code.isEmpty else { return nil }
        let hasError = markdown_ts_node_has_error(markdown_ts_tree_root_node(pointer))
        var result: (tree: SyntaxTree, start: Int)?
        // In Swift, the beginning of a comment is also a valid operator.
        for ending in language.endings where hasError || ending == "*/" {
            guard let tree = SyntaxTree(code + ending.utf16, language: language, previous: self, isCancelled: isCancelled),
                  let parts = try tree.parts(in: code.count - 1 ..< code.count + 1, isCancelled: isCancelled)
            else { return nil }
            let start = parts.lazy.filter { part in
                switch part.capture {
                case .token(.comment), .token(.string): part.range.contains(self.code.count)
                case .embedded: part.range.upperBound == self.code.count
                default: false
                }
            }.map(\.range.lowerBound).min()
            // A comment can contain quotes, and a string can contain the beginning of a comment. The outer one starts first.
            if let start, start < min(code.count, result?.start ?? .max) { result = (tree, start) }
        }
        return result?.tree
    }

    /// Returns everything that a rule applies to.
    private func parts(in range: Range<Int>, isCancelled: () -> Bool) throws(SyntaxQueryError) -> [Part]? {
        let query = try SyntaxQuery.query(for: language)
        let cursor = markdown_ts_query_cursor_new()
        defer { markdown_ts_query_cursor_delete(cursor) }
        // How many unfinished matches Tree-sitter follows at once. Only rules for lists of any length would need more.
        markdown_ts_query_cursor_set_match_limit(cursor, 256)
        markdown_ts_query_cursor_set_byte_range(cursor, UInt32(range.lowerBound * 2), UInt32(range.upperBound * 2))

        var parts: [Part] = []
        let isComplete = withoutActuallyEscaping(isCancelled) { isCancelled in
            var cancellation = Cancellation(isCancelled: isCancelled)
            return withUnsafeMutablePointer(to: &cancellation) { cancellation in
                var options = TSQueryCursorOptions(payload: cancellation) { state in
                    state?.pointee.payload.assumingMemoryBound(to: Cancellation.self).pointee.check() ?? false
                }
                return withUnsafePointer(to: &options) { options in
                    let root = markdown_ts_tree_root_node(pointer)
                    markdown_ts_query_cursor_exec_with_options(cursor, query.pointer, root, options)
                    var match = TSQueryMatch()
                    while markdown_ts_query_cursor_next_match(cursor, &match) {
                        guard query.isValid(match, text: text) else { continue }
                        for capture in UnsafeBufferPointer(start: match.captures, count: Int(match.capture_count)) {
                            parts.append(Part(
                                range: self.range(of: capture.node),
                                rule: match.pattern_index,
                                capture: query.capture(at: capture.index),
                            ))
                        }
                    }
                    return !cancellation.pointee.wasRequested
                }
            }
        }
        return isComplete ? parts : nil
    }

    private func range(of node: TSNode) -> Range<Int> {
        let start = min(Int(markdown_ts_node_start_byte(node)) / 2, code.count)
        return start ..< max(start, min(Int(markdown_ts_node_end_byte(node)) / 2, code.count))
    }

    private func text(of node: TSNode) -> ArraySlice<UInt16> {
        code[range(of: node)]
    }
}

private struct Part {
    let range: Range<Int>
    let rule: UInt16
    let capture: SyntaxQuery.Capture
}

extension [Part] {
    /// Puts outer parts before the ones they contain, and earlier rules before later ones.
    fileprivate mutating func sort() {
        sort { lhs, rhs in
            (lhs.range.lowerBound, -lhs.range.upperBound, lhs.rule) < (rhs.range.lowerBound, -rhs.range.upperBound, rhs.rule)
        }
    }
}

/// What Tree-sitter reads.
private struct Source {
    // MARK: - Public Properties
    let bytes: UnsafeRawBufferPointer
    var cancellation: Cancellation

    static let read: @convention(c) (
        UnsafeMutableRawPointer?, UInt32, TSPoint, UnsafeMutablePointer<UInt32>?,
    ) -> UnsafePointer<CChar>? = { payload, offset, _, count in
        guard let source = payload?.assumingMemoryBound(to: Source.self), offset < source.pointee.bytes.count,
              !source.pointee.cancellation.check(), let start = source.pointee.bytes.baseAddress
        else {
            count?.pointee = 0
            return nil
        }
        count?.pointee = UInt32(min(source.pointee.bytes.count - Int(offset), Source.partLength))
        return (start + Int(offset)).assumingMemoryBound(to: CChar.self)
    }

    // MARK: - Private Properties
    /// Some parsers look ahead for the end of a string again and again, without asking whether they should stop. Therefore
    /// they get the code in small parts, and nothing more after the cancellation.
    private static let partLength = 4096
}

private struct Cancellation {
    // MARK: - Public Properties
    let isCancelled: () -> Bool
    private(set) var wasRequested = false

    // MARK: - Methods
    mutating func check() -> Bool {
        if !wasRequested { wasRequested = isCancelled() }
        return wasRequested
    }
}

extension ArraySlice<UInt16> {
    /// The line and the number of bytes after its beginning.
    fileprivate var endPoint: TSPoint {
        let newline = UInt16(0x0A)
        let lineStart = lastIndex(of: newline).map { $0 + 1 } ?? startIndex
        return TSPoint(row: UInt32(count { $0 == newline }), column: UInt32((endIndex - lineStart) * 2))
    }
}
