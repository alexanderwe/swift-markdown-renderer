#if SyntaxHighlighting
import Foundation
import MarkdownRendererSyntax
import os

/// Highlights code with [Tree-sitter](https://tree-sitter.github.io), which parses it instead of searching for words.
///
/// It only exists with the package trait `SyntaxHighlighting`, which is off by default because the parsers of all languages take
/// up several megabytes. Turn it on in `Package.swift`:
///
/// ```swift
/// .package(
///     url: "https://github.com/alexanderwe/swift-markdown-renderer",
///     .upToNextMinor(from: "0.1.0"),
///     traits: ["SyntaxHighlighting"]
/// )
/// ```
///
/// In Xcode, select the project, then the tab *Package Dependencies*, and turn on `SyntaxHighlighting` in the column *Traits*.
///
/// Every view then uses this highlighter. The language is the first word after the opening fence of a code block. Short forms
/// such as `js` or `py` work as well:
///
/// Bash, C, CSS, Diff, Go, HTML, Java, JavaScript, JSON, JSX, Python, Ruby, Rust, Swift, TOML, TSX, TypeScript, XML, YAML
///
/// Code in other languages, without a language, or with more than 200,000 characters stays as it is. The same is true for code
/// that takes too long, because it can come from untrusted sources.
public struct TreeSitterHighlighter: MarkdownSyntaxHighlighter {
    // MARK: - Initializers
    public init() {}

    // MARK: - Methods
    @concurrent
    public func tokens(in code: String, language: String) async -> [MarkdownSyntaxToken] {
        highlight(code, language: language, previous: nil).tokens
    }
}

extension TreeSitterHighlighter: IncrementalSyntaxHighlighter {
    private enum State {
        case tree(SyntaxTree)
        /// More of the same code would only take longer.
        case gaveUp
    }

    // MARK: - Private Properties
    /// The number of UTF-16 code units. The memory for the structure of the code grows with it.
    private static let maximumLength = 200_000
    /// Usual code needs less than a hundredth of it.
    private static let maximumTime = Duration.milliseconds(500)

    // MARK: - Methods
    func knows(_ language: String) -> Bool {
        SyntaxLanguage(name: language) != nil
    }

    func highlight(_ code: String, language: String, previous: (any Sendable)?) -> SyntaxProgress {
        guard let language = SyntaxLanguage(name: language) else { return SyntaxProgress() }
        var tree: SyntaxTree?
        switch previous as? State {
        case let .tree(previous): tree = previous
        case .gaveUp: return SyntaxProgress(state: State.gaveUp)
        case nil: break
        }
        guard code.utf16.count <= Self.maximumLength else { return SyntaxProgress(state: State.gaveUp) }

        // The time of this thread, because other work of the device says nothing about the code.
        let end = ThreadTime.now + Self.maximumTime
        let isCancelled = { Task.isCancelled || ThreadTime.now > end }
        guard let tree = SyntaxTree(code, language: language, previous: tree, isCancelled: isCancelled),
              let tokens = tokens(of: tree, isCancelled: isCancelled)
        else { return SyntaxProgress(state: State.gaveUp) }
        return SyntaxProgress(
            tokens: tokens.map { MarkdownSyntaxToken(NSRange($0.range), kind: MarkdownSyntaxToken.Kind($0.kind)) },
            state: State.tree(tree),
        )
    }

    private func tokens(of tree: SyntaxTree, isCancelled: () -> Bool) -> [SyntaxToken]? {
        do {
            return try tree.tokens(isCancelled: isCancelled)
        } catch {
            // The rules are a part of the package, and a test reads all of them. So the app was built without its resources.
            Logger.syntax.fault("The rules for a language are missing. \(String(describing: error), privacy: .public)")
            return nil
        }
    }
}

/// How long the current thread has been running.
private enum ThreadTime {
    static var now: Duration { .nanoseconds(Int64(clamping: clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID))) }
}

extension MarkdownSyntaxToken.Kind {
    fileprivate init(_ kind: SyntaxToken.Kind) {
        self = switch kind {
        case .attribute: .attribute
        case .comment: .comment
        case .constant: .constant
        case .deleted: .deleted
        case .escape: .escape
        case .function: .function
        case .inserted: .inserted
        case .keyword: .keyword
        case .number: .number
        case .property: .property
        case .string: .string
        case .tag: .tag
        case .type: .type
        }
    }
}
#endif
