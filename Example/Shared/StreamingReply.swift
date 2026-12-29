import Foundation
import MarkdownRenderer
import Observation

/// An answer that arrives piece by piece, like the output of a language model. An app would receive the pieces from a server.
@MainActor
@Observable
final class StreamingReply {
    // MARK: - Public Properties
    /// The part of the answer that has arrived so far. Only the view that shows it is updated when it grows.
    let text: MarkdownStream

    /// Whether nothing is missing anymore, or nothing more is wanted.
    private(set) var isFinished: Bool

    // MARK: - Private Properties
    /// The remaining pieces. A token of a language model has about four characters.
    @ObservationIgnored private var tokens: ArraySlice<Substring>

    // MARK: - Initializers
    /// - Parameter initialShare: The share of the answer that is already there, between 0 and 1.
    init(answer: String, initialShare: Double = 0) {
        var tokens: [Substring] = []
        var rest = Substring(answer)
        while !rest.isEmpty {
            tokens.append(rest.prefix(4))
            rest = rest.dropFirst(4)
        }
        let initialCount = Int(Double(tokens.count) * initialShare)
        self.text = MarkdownStream(tokens.prefix(initialCount).joined())
        self.tokens = tokens.dropFirst(initialCount)
        self.isFinished = initialCount == tokens.count
        if isFinished {
            text.finish()
        }
    }

    // MARK: - Methods
    func receive(tokenCount: Int) {
        text.append(tokens.prefix(tokenCount).joined())
        tokens = tokens.dropFirst(tokenCount)
        if tokens.isEmpty {
            stop()
        }
    }

    /// Keeps what has arrived so far.
    func stop() {
        tokens = []
        isFinished = true
        text.finish()
    }

    /// Receives the whole answer at a steady rate. Several tokens arrive at once if the rate is higher than 60 per second.
    ///
    /// The answer stays incomplete if the task is cancelled.
    func stream(tokensPerSecond: () -> Double) async {
        let clock = ContinuousClock()
        var last = clock.now
        var due = 0.0
        while !isFinished {
            try? await clock.sleep(for: .milliseconds(16))
            guard !Task.isCancelled else { return }
            let now = clock.now
            due += (now - last) / .seconds(1) * tokensPerSecond()
            last = now
            guard due >= 1 else { continue }
            receive(tokenCount: Int(due))
            due -= due.rounded(.down)
        }
    }
}
