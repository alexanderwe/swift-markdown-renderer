#if SyntaxHighlighting && !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// What the parsers recognize is tested in `MarkdownRendererSyntaxTests`.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct TreeSitterHighlighterTests {
    // MARK: - Private Properties
    private let highlighter = TreeSitterHighlighter()

    // MARK: - Methods
    private func descriptions(_ code: String, _ language: String) async -> [String] {
        await highlighter.tokens(in: code, language: language).map { $0.description(in: code) }
    }

    @Test("Code is highlighted by default, also in a view of SwiftUI")
    func isTheDefault() async throws {
        let host = HostedView(MarkdownView("```swift\nlet a = \"b\"\n```"))
        let view = try #require(host.textView)
        #expect(view.syntaxHighlighter is TreeSitterHighlighter)
        while view.controller.layout.units.first?.codeColors?.tokens.isEmpty != false {
            try await Task.sleep(for: .milliseconds(1))
        }
        #expect(view.controller.layout.units[0].codeColors?.tokens.map(\.kind) == [.keyword, .string])

        host.content = MarkdownView("```swift\nlet a = \"b\"\n```")
        #expect(HostedView(MarkdownView("a").markdownSyntaxHighlighter(nil)).textView?.syntaxHighlighter == nil)
    }

    @Test("Languages are known by all of their names, and others are left alone")
    func knowsLanguages() async {
        #expect(await descriptions("return 1", "js") == ["keyword return", "number 1"])
        #expect(await descriptions("return 1", "JavaScript") == ["keyword return", "number 1"])
        #expect(await descriptions("return 1", "brainfuck").isEmpty)
        #expect(highlighter.knows("PY") && !highlighter.knows("brainfuck") && !highlighter.knows(""))
    }

    @Test("Very long code stays as it is, and is not tried again while it grows")
    func limitsTheLength() {
        let code = String(repeating: "let a = 1\n", count: 20001)
        let progress = highlighter.highlight(code, language: "swift", previous: nil)
        #expect(progress.tokens.isEmpty && progress.state != nil)
        #expect(highlighter.highlight("let a", language: "swift", previous: progress.state).tokens.isEmpty)
        let short = highlighter.highlight(String(code.prefix(100_000)), language: "swift", previous: nil)
        #expect(short.tokens.count == 20000)
    }

    /// Every opening bracket could be the beginning of something else, so the time grows with the square of the length.
    @Test("Code that was made to take long is given up")
    func limitsTheTime() {
        let code = String(repeating: "\"\\(", count: 30000)
        let time = ContinuousClock().measure {
            #expect(highlighter.highlight(code, language: "swift", previous: nil).tokens.isEmpty)
        }
        // Other tests use the processors at the same time.
        #expect(time < .seconds(10))
    }

    @Test("Code that is received in small parts has the same colors in the end")
    func streams() async throws {
        let source = "```swift\n/// Greets.\nfunc greet(_ name: String) -> String {\n    \"Hello, \\(name)!\" // 1\n}\n```\n\nEnd"
        let controller = DocumentController(
            engine: .isolated(),
            syntaxStore: SyntaxStore(),
            syntaxHighlighter: highlighter,
        )
        for length in Array(stride(from: 1, to: source.count, by: 3)) + [source.count] {
            controller.show(MarkdownDocument(parsing: String(source.prefix(length))), isAnimated: true)
            controller.updateLayout(width: 400)
            if length % 4 == 0 { try await Task.sleep(for: .milliseconds(1)) }
        }
        let code = try #require(controller.layout.units[0].segment.codeChunk?.code)
        let expected = await descriptions(code, "swift")
        #expect(expected.count == 10)
        while controller.layout.units[0].codeColors?.tokens.map({ $0.description(in: code) }) != expected {
            try await Task.sleep(for: .milliseconds(1))
        }
    }
}
#endif
