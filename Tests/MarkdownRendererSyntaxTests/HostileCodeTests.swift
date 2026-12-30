import Foundation
import Testing
@testable import MarkdownRendererSyntax

/// Code can come from anybody. Whatever it is, a parser must neither crash nor run for long after it was cancelled.
///
/// These tests find more with the Address Sanitizer: `swift test --sanitize address --filter HostileCodeTests`.
struct HostileCodeTests {
    // MARK: - Private Properties
    private static let limit = Duration.milliseconds(100)

    // MARK: - Methods
    /// Returns the time of this thread, because the other tests run at the same time.
    private func parse(_ code: String, _ language: SyntaxLanguage) throws(SyntaxQueryError) -> Duration {
        func now() -> Duration { .nanoseconds(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)) }
        let start = now()
        let isCancelled = { now() - start > Self.limit }
        _ = try SyntaxTree(code, language: language, isCancelled: isCancelled)?.tokens(isCancelled: isCancelled)
        return now() - start
    }

    @Test("Random characters", arguments: SyntaxLanguage.allCases)
    func randomCharacters(_ language: SyntaxLanguage) throws {
        var random = SeededGenerator(seed: 1)
        let syntax = Array("(){}[]<>\"'`$#@!%&*\\/|:;,.=+-~^?_ \n\t\r0aZé👩‍👩‍👧\u{0}\u{FEFF}\u{202E}")
        for _ in 0 ..< 150 {
            let count = Int.random(in: 1 ... 400, using: &random)
            let code = String((0 ..< count).compactMap { _ in syntax.randomElement(using: &random) })
            _ = try parse(code, language)
        }
    }

    @Test("Valid code with random mistakes", arguments: SyntaxLanguageTests.examples)
    func mutations(_ language: SyntaxLanguage, _ example: String) throws {
        var random = SeededGenerator(seed: 2)
        let code = Array(unmarked(example))
        var tree: SyntaxTree?
        for _ in 0 ..< 150 {
            var code = code
            for _ in 0 ..< Int.random(in: 1 ... 6, using: &random) {
                let start = Int.random(in: 0 ..< code.count, using: &random)
                let end = min(code.count, start + Int.random(in: 0 ... 30, using: &random))
                switch Int.random(in: 0 ... 2, using: &random) {
                case 0: code.removeSubrange(start ..< end)
                case 1: code.insert(contentsOf: code[start ..< end], at: Int.random(in: 0 ... code.count, using: &random))
                default: code.insert(contentsOf: String(repeating: "\"{(`<#", count: 3), at: start)
                }
                if code.isEmpty { break }
            }
            tree = SyntaxTree(String(code), language: language, previous: tree, isCancelled: { false })
            _ = try tree?.tokens(isCancelled: { false })
        }
    }

    @Test("Extreme nesting and long lines", arguments: SyntaxLanguage.allCases)
    func extremes(_ language: SyntaxLanguage) throws {
        let parts = [
            "(", "[", "{", "<", "<a>", "((a)", "{\"a\":", "[[", "if a { ", "\"\\(", "`${", "\"$(", "#{", "/*", "- ", "- - ",
            "a: ",
            "a(",
            "*", "&", "\\", "\"", "'", "\"\"\"", "@", "#", "\n ", "\n\t", " \n", "<<A\n", "r#\"", "=begin\n", "a.", "a?", "!",
            "-",
        ]
        for part in parts {
            let code = String(repeating: part, count: 10000 / part.utf16.count)
            // Stopping takes a moment as well, especially with the Address Sanitizer.
            #expect(try parse(code, language) < .seconds(2), "\(part)")
        }
    }

    @Test("Indentation that gets deeper with each line", arguments: [SyntaxLanguage.python, .yaml, .ruby, .html])
    func deepIndentation(_ language: SyntaxLanguage) throws {
        for line in ["if a:", "a:", "- a:", "def a", "<a>"] {
            let code = (0 ..< 600).map { String(repeating: " ", count: $0) + line }.joined(separator: "\n")
            _ = try parse(code, language)
            // The parser also has to remember that a string is open.
            _ = try parse(code + "\n" + String(repeating: " ", count: 600) + "f'''{\nx", language)
        }
    }

    @Test("Mistakes of the parsers that are corrected by Scripts/update-parsers.py")
    func correctedMistakes() throws {
        #expect(try marked("#if a\n#endif", as: .swift) == "⟨#if a:attribute⟩\n⟨#endif:attribute⟩")
        let names = [String(repeating: "A", count: 300)] + (0 ..< 80).map { "B\($0)" }
        let code = names.map { "f(<<\($0))\n" }.joined() + names.map { "text\n\($0)\n" }.joined()
        _ = try parse(code, .ruby)
    }
}

/// Creates the same numbers each time.
private struct SeededGenerator: RandomNumberGenerator {
    // MARK: - Public Properties
    var state: UInt64

    // MARK: - Initializers
    init(seed: UInt64) { state = seed }

    // MARK: - Methods
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var result = state
        result = (result ^ (result >> 30)) &* 0xBF58_476D_1CE4_E5B9
        result = (result ^ (result >> 27)) &* 0x94D0_49BB_1331_11EB
        return result ^ (result >> 31)
    }
}
