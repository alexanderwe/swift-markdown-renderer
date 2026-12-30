import Foundation
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

struct HighlightedCodeTests {
    private func code(_ parts: String..., language: String? = "swift") throws -> BlockCode {
        let chunks = parts.map { MarkdownSegment.CodeChunk(language: language, code: $0, isFirst: true, isLast: true) }
        return try #require(BlockCode(chunks))
    }

    private func descriptions(_ highlighted: HighlightedCode) -> [[String]] {
        zip(highlighted.tokens, highlighted.code.parts).map { tokens, part in tokens.map { $0.description(in: part) } }
    }

    private func highlighted(_ code: BlockCode) -> HighlightedCode {
        HighlightedCode(StubHighlighter.tokens(in: code.text), of: code, previous: nil)
    }

    @Test("Tokens are split between the parts of long code")
    func splitsTokens() throws {
        let code = try code("a /* b", "", "c", "d */ e")
        #expect(code.text == "a /* b\n\nc\nd */ e")
        let comment = NSRange(location: 2, length: 12)
        let highlighted = HighlightedCode([MarkdownSyntaxToken(comment, kind: .comment)], of: code, previous: nil)
        #expect(descriptions(highlighted) == [["comment /* b"], [], ["comment c"], ["comment d */"]])
    }

    @Test("What an app returns by mistake does no harm")
    func ignoresInvalidTokens() throws {
        let code = try code("ab", "cd")
        let ranges = [(-5, 3), (-1, 2), (0, 1), (4, 100), (5, 1), (100, 1), (1, 0), (2, 1), (NSNotFound, 0), (3, .max - 10)]
        let tokens = ranges.map { MarkdownSyntaxToken(NSRange(location: $0.0, length: $0.1), kind: .type) }
        #expect(descriptions(HighlightedCode(tokens, of: code, previous: nil)) == [["type a"], ["type d", "type cd"]])
        #expect(try HighlightedCode(tokens, of: self.code(""), previous: nil).tokens == [[]])
    }

    @Test("Code without a language is not highlighted")
    func requiresALanguage() {
        for language in [nil, ""] {
            let chunk = MarkdownSegment.CodeChunk(language: language, code: "a", isFirst: true, isLast: true)
            #expect(BlockCode([chunk]) == nil)
        }
    }

    @Test("Code that grows keeps its colors until the new ones are known", arguments: [
        ("let a", "let a = 1", ["keyword let"]),
        ("le", "let a", []),
        // The rest of a string belongs to it, but not what follows after its end.
        ("let a = \"b", "let a = \"b let", ["keyword let", "string \"b let"]),
        ("let a = \"", "let a = \"b", ["keyword let", "string \"b"]),
        ("let a = \"b\"", "let a = \"b\" let", ["keyword let", "string \"b\""]),
        ("let a = \"b", "let a = \"b\nlet", ["keyword let", "string \"b"]),
        // A change in the middle, as in an editor with a preview.
        ("let a = 1\nlet b = \"c\"", "let a = 1234\nlet b = \"c\"", ["keyword let", "keyword let", "string \"c\""]),
        ("let a\nlet b", "let a\n\nlet b", ["keyword let", "keyword let"]),
        ("let a", "let let a", ["keyword let"]),
        ("let a = \"b\"", "x", []),
        ("let", "", []),
        ("let 👩‍👩‍👧 \"é", "let 👩‍👩‍👧 \"é👍🏽", ["keyword let", "string \"é👍🏽"]),
    ])
    func adaptsTokens(old: String, new: String, expected: [String]) throws {
        let adapted = try highlighted(code(old)).adapted(to: code(new))
        #expect(try adapted.code == code(new))
        #expect(descriptions(adapted) == [expected])
    }

    @Test("Finished parts stay the same if another one is added")
    func adaptsLongCode() throws {
        let old = try code("let a", "let b")
        let new = try code("let a", "let b = 1", "let c")
        #expect(descriptions(highlighted(old).adapted(to: new)) == [["keyword let"], ["keyword let"], []])
        #expect(new.continues(old) && !old.continues(new) && !old.continues(old))
        #expect(try !new.continues(code("let a", "let c")) && !new.continues(code("let a", "let b", language: "c")))
        let other = try code("let a", language: "python")
        #expect(descriptions(highlighted(old).adapted(to: other)) == [[]])
    }
}
