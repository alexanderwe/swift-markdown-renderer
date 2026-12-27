import Foundation
import Observation

/// An answer that arrives piece by piece, like the output of a language model.
///
/// It is separate from the list of messages, so that a new piece only updates a single row.
@MainActor
@Observable
final class StreamingReply {
    /// The part of the answer that has arrived so far.
    private(set) var source: String

    /// The remaining pieces. A token of a language model has about four characters.
    @ObservationIgnored private var tokens: ArraySlice<Substring>

    /// Whether nothing is missing anymore, or nothing more is wanted.
    private(set) var isFinished: Bool

    /// - Parameter initialShare: The share of the answer that is already there, between 0 and 1.
    init(answer: String, initialShare: Double = 0) {
        var tokens: [Substring] = []
        var rest = Substring(answer)
        while !rest.isEmpty {
            tokens.append(rest.prefix(4))
            rest = rest.dropFirst(4)
        }
        let initialCount = Int(Double(tokens.count) * initialShare)
        self.source = tokens.prefix(initialCount).joined()
        self.tokens = tokens.dropFirst(initialCount)
        self.isFinished = initialCount == tokens.count
    }

    func receive(tokenCount: Int) {
        source += tokens.prefix(tokenCount).joined()
        tokens = tokens.dropFirst(tokenCount)
        if tokens.isEmpty {
            stop()
        }
    }

    /// Keeps what has arrived so far.
    func stop() {
        tokens = []
        isFinished = true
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
