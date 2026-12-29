import Foundation
import Synchronization
@testable import MarkdownRenderer

/// Finds the word `let` and strings, and remembers which code it was asked for.
final class StubHighlighter: MarkdownSyntaxHighlighter {
    private struct State {
        var codes: [String] = []
        var isBlocked = false
        var blocked: [CheckedContinuation<Void, Never>] = []
        var cancellations = 0
    }

    // MARK: - Public Properties
    var codes: [String] { state.withLock(\.codes) }
    var cancellations: Int { state.withLock(\.cancellations) }

    // MARK: - Private Properties
    private let state = Mutex(State())

    // MARK: - Initializers
    /// - Parameter isBlocked: Whether every call waits for ``unblock()``.
    init(isBlocked: Bool = false) {
        state.withLock { $0.isBlocked = isBlocked }
    }

    // MARK: - Methods
    func unblock() {
        let blocked = state.withLock { state in
            state.isBlocked = false
            defer { state.blocked = [] }
            return state.blocked
        }
        blocked.forEach { $0.resume() }
    }

    func tokens(in code: String, language _: String) async -> [MarkdownSyntaxToken] {
        await withCheckedContinuation { continuation in
            let isBlocked = state.withLock { state in
                state.codes.append(code)
                if state.isBlocked { state.blocked.append(continuation) }
                return state.isBlocked
            }
            if !isBlocked { continuation.resume() }
        }
        if Task.isCancelled { state.withLock { $0.cancellations += 1 } }
        return Self.tokens(in: code)
    }

    static func tokens(in code: String) -> [MarkdownSyntaxToken] {
        code.matches(of: /\blet\b/).map { MarkdownSyntaxToken(NSRange($0.range, in: code), kind: .keyword) }
            + code.matches(of: /"[^"\n]*"?/).map { MarkdownSyntaxToken(NSRange($0.range, in: code), kind: .string) }
    }
}

extension MarkdownSyntaxToken {
    /// The kind and the text of a token, which is easier to read than its position.
    func description(in code: String) -> String {
        "\(kind) \((code as NSString).substring(with: range))"
    }
}
