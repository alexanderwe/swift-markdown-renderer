import Foundation
import MarkdownRendererCore

/// The code of a whole block. The layout splits long ones, but a part alone could begin within a comment.
struct BlockCode: Sendable, Hashable {
    // MARK: - Public Properties
    let language: String
    /// The code in the parts of the layout. There is a line break between two of them.
    let parts: [String]

    var text: String { parts.count == 1 ? parts[0] : parts.joined(separator: "\n") }

    // MARK: - Initializers
    /// - Parameter chunks: All parts of a block.
    /// - Returns: `nil` if the source does not name a language.
    init?(_ chunks: some Collection<MarkdownSegment.CodeChunk>) {
        guard let language = chunks.first?.language, !language.isEmpty else { return nil }
        self.language = language
        self.parts = chunks.map(\.code)
    }

    // MARK: - Methods
    /// Whether the code is the same with something added at its end.
    func continues(_ previous: BlockCode) -> Bool {
        guard language == previous.language, let last = previous.parts.last, parts.count >= previous.parts.count,
              parts != previous.parts, parts.starts(with: previous.parts.dropLast())
        else { return false }
        return parts[previous.parts.count - 1].hasPrefix(last)
    }

    /// Two blocks are rarely the same at both ends and different in between.
    func hash(into hasher: inout Hasher) {
        hasher.combine(language)
        hasher.combine(parts.count)
        hasher.combine(parts.first)
        hasher.combine(parts.last)
    }
}

/// Tokens for every part of a block, relative to the beginning of the part.
struct HighlightedCode: Sendable {
    // MARK: - Public Properties
    let code: BlockCode
    let tokens: [[MarkdownSyntaxToken]]

    /// The approximate memory use in bytes.
    var cost: Int {
        500 + tokens.reduce(0) { $0 + $1.count * MemoryLayout<MarkdownSyntaxToken>.stride }
            + code.parts.reduce(0) { $0 + $1.utf8.count }
    }

    // MARK: - Initializers
    init(code: BlockCode, tokens: [[MarkdownSyntaxToken]]) {
        self.code = code
        self.tokens = tokens
    }

    /// Splits the tokens of the whole code. Can take a moment for long code.
    ///
    /// - Parameter previous: The result for an earlier version. Parts with the same tokens share their memory with it, so that it
    ///   takes no time to find out that nothing has to be drawn again.
    init(_ tokens: [MarkdownSyntaxToken], of code: BlockCode, previous: HighlightedCode?) {
        var starts: [Int] = []
        var end = -1
        for part in code.parts {
            starts.append(end + 1)
            end += 1 + part.utf16.count
        }
        let whole = NSRange(location: 0, length: max(0, end))
        var parts = [[MarkdownSyntaxToken]](repeating: [], count: code.parts.count)
        for token in tokens {
            let range = NSIntersectionRange(token.range, whole)
            guard range.length > 0 else { continue }
            var index = starts.partitioningIndex { $0 > range.location } - 1
            while index < starts.count, starts[index] < NSMaxRange(range) {
                let partEnd = index + 1 < starts.count ? starts[index + 1] - 1 : end
                let part = NSIntersectionRange(range, NSRange(location: starts[index], length: partEnd - starts[index]))
                if part.length > 0 {
                    let range = NSRange(location: part.location - starts[index], length: part.length)
                    parts[index].append(MarkdownSyntaxToken(range, kind: token.kind))
                }
                index += 1
            }
        }
        if let previous {
            for index in parts.indices where index < previous.tokens.count && parts[index] == previous.tokens[index] {
                parts[index] = previous.tokens[index]
            }
        }
        self.init(code: code, tokens: parts)
    }

    // MARK: - Methods

    // MARK: Changes
    /// Returns the tokens that are probably right for another version of the code, until the real ones are known.
    ///
    /// Without them, code would lose its colors for a moment whenever more of it arrives.
    func adapted(to newCode: BlockCode) -> HighlightedCode {
        guard newCode.language == code.language else {
            return HighlightedCode(code: newCode, tokens: newCode.parts.map { _ in [] })
        }
        return HighlightedCode(code: newCode, tokens: newCode.parts.indices.map { index in
            guard index < code.parts.count else { return [] }
            return Self.adapted(tokens[index], from: code.parts[index], to: newCode.parts[index])
        })
    }

    private static func adapted(_ tokens: [MarkdownSyntaxToken], from old: String, to new: String) -> [MarkdownSyntaxToken] {
        guard old != new, !tokens.isEmpty else { return tokens }
        let (oldLength, newLength) = (old.utf16.count, new.utf16.count)
        let prefix = zip(old.utf16, new.utf16).prefix { $0 == $1 }.count
        let suffix = zip(old.utf16.reversed(), new.utf16.reversed())
            .prefix(min(oldLength, newLength) - prefix)
            .prefix { $0 == $1 }.count

        return tokens.compactMap { token in
            var token = token
            if token.range.location >= oldLength - suffix, suffix > 0 {
                token.range.location += newLength - oldLength
            } else if prefix == oldLength, NSMaxRange(token.range) == oldLength, token.isOpen(in: old) {
                // The rest of a string or a comment that is still being received.
                token.range.length += new.utf16.dropFirst(oldLength).prefix { $0 != 0x0A }.count
            } else if NSMaxRange(token.range) > prefix {
                return nil
            }
            return token
        }
    }
}

extension MarkdownSyntaxToken {
    /// Whether text that is added after the token probably belongs to it.
    ///
    /// - Parameter code: Code that ends with the token.
    fileprivate func isOpen(in code: String) -> Bool {
        switch kind {
        case .comment: !code.hasSuffix("*/") && !code.hasSuffix("-->")
        case .string: range.length == 1 || !["\"", "'", "`"].contains(code.last)
        default: false
        }
    }
}
