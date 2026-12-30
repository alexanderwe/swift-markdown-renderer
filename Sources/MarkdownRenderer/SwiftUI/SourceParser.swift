import Foundation
import MarkdownRendererCore
import Observation

/// Turns the source of a ``MarkdownView`` into documents while SwiftUI evaluates the body of the view.
///
/// - Short sources are parsed at once, so a message is complete in its first frame.
/// - The beginning of a long source is parsed at once as well, so there is something to show, and the rest in the background.
/// - If a source grows, only the new text is parsed. This also moves to the background as soon as it takes too long.
@MainActor
@Observable
final class SourceParser {
    struct Input: Sendable, Equatable {
        var source: String
        /// Whether no more text is expected. Otherwise, markup that is still open is shown as if it were closed.
        var isComplete = true
        var options = MarkdownParsingOptions()
    }

    struct Output {
        var document: MarkdownDocument
        /// Whether the document continues the previous one, so that the new text can appear with an animation.
        var isContinuation: Bool
    }

    // MARK: - Public Properties
    /// The number of bytes to parse at once. This takes less than a millisecond on a Mac.
    static let synchronousLength = 16384

    // MARK: - Private Properties
    /// The time the main thread may spend on the new text of a growing source.
    private let budget: Duration

    /// Increased when the background task has finished, so that the view evaluates its body again.
    private var revision = 0

    /// What the view asked for most recently.
    @ObservationIgnored private var input: Input?
    /// What the view shows, which is less than it asked for while the background task is running.
    @ObservationIgnored private var parsed: ParsedSource?
    @ObservationIgnored private var isContinuation = false
    @ObservationIgnored private var task: Task<Void, Never>?

    // MARK: - Initializers
    init(budget: Duration = .milliseconds(4)) {
        self.budget = budget
    }

    deinit {
        task?.cancel()
    }

    // MARK: - Methods
    /// Returns the best document that is available without blocking the main thread.
    ///
    /// Calling it from the body of a view is safe. Equal inputs give the same result, and only the background task changes
    /// the property that is observed.
    func output(for input: Input) -> Output {
        _ = revision
        if let parsed, input != parsed.input {
            if let previous = self.input, input.options == previous.options, input.source.continues(previous.source) {
                self.input = input
                // The background task ends by asking for the output again, and then it is time for the new text.
                if task == nil {
                    append(to: parsed, input)
                }
            } else {
                start(with: input)
            }
        } else if parsed == nil {
            start(with: input)
        }
        return Output(document: parsed?.document ?? MarkdownDocument(parsing: ""), isContinuation: isContinuation)
    }

    private func start(with input: Input) {
        task?.cancel()
        task = nil
        self.input = input
        isContinuation = false
        let parser = MarkdownIncrementalParser(options: input.options)
        if input.source.utf8.count <= Self.synchronousLength {
            parsed = ParsedSource(input, continuing: parser)
        } else {
            let beginning = Input(
                source: input.source.beginning(utf8Count: Self.synchronousLength),
                isComplete: false,
                options: input.options,
            )
            let parsed = ParsedSource(beginning, continuing: parser)
            self.parsed = parsed
            appendInBackground(to: parsed, input, isContinuation: false)
        }
    }

    private func append(to parsed: ParsedSource, _ input: Input) {
        let newLength = input.source.utf8.count - parsed.input.source.utf8.count
        if parsed.duration > budget || newLength > Self.synchronousLength {
            appendInBackground(to: parsed, input, isContinuation: true)
        } else {
            self.parsed = ParsedSource(input, continuing: parsed.parser)
            isContinuation = true
        }
    }

    private func appendInBackground(to parsed: ParsedSource, _ input: Input, isContinuation: Bool) {
        task = Task { [weak self] in
            let parsed = await ParsedSource.make(input, continuing: parsed.parser)
            guard !Task.isCancelled, let self else { return }
            task = nil
            self.parsed = parsed
            self.isContinuation = isContinuation
            revision += 1
        }
    }
}

/// The result of parsing an input, and everything needed to continue when it grows.
private struct ParsedSource: Sendable {
    // MARK: - Public Properties
    let input: SourceParser.Input
    let parser: MarkdownIncrementalParser
    let document: MarkdownDocument
    let duration: Duration

    // MARK: - Initializers
    init(_ input: SourceParser.Input, continuing parser: MarkdownIncrementalParser) {
        let clock = ContinuousClock()
        let start = clock.now
        var parser = parser
        parser.append(input.source.droppingFirst(utf8Count: parser.source.utf8.count))
        self.document = input.isComplete ? parser.document : parser.provisionalDocument
        self.duration = clock.now - start
        self.input = input
        self.parser = parser
    }

    // MARK: - Methods
    @concurrent
    static func make(_ input: SourceParser.Input, continuing parser: MarkdownIncrementalParser) async -> ParsedSource {
        ParsedSource(input, continuing: parser)
    }
}

extension String {
    /// Whether the string starts with another one, so that only the rest has to be parsed.
    ///
    /// Comparing bytes is much faster than comparing characters. It also accepts a combining character at the end, which
    /// changes the last character without changing its bytes.
    func continues(_ beginning: String) -> Bool {
        let result = utf8.withContiguousStorageIfAvailable { bytes in
            beginning.utf8.withContiguousStorageIfAvailable { beginning in
                guard beginning.count <= bytes.count else { return false }
                guard let start = beginning.baseAddress, let other = bytes.baseAddress else { return true }
                return memcmp(start, other, beginning.count) == 0
            }
        }
        return (result ?? nil) ?? utf8.starts(with: beginning.utf8)
    }

    fileprivate func droppingFirst(utf8Count count: Int) -> String {
        String(self[utf8.index(startIndex, offsetBy: count)...])
    }

    /// Ends with a complete line if possible, because a row of a table that is cut off would look different.
    fileprivate func beginning(utf8Count count: Int) -> String {
        // An index in the middle of a Unicode scalar is fine, because slices round it down.
        let limit = utf8.index(startIndex, offsetBy: count)
        return String(self[..<(utf8[..<limit].lastIndex(of: UInt8(ascii: "\n")) ?? limit)])
    }
}
