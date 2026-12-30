import Foundation
import MarkdownRenderer

/// A piece of work that is measured many times.
struct Benchmark {
    // MARK: - Public Properties
    let id: String
    let title: String

    /// The size of the Markdown that is processed by one call of ``work``.
    let byteCount: Int

    /// The number of steps in one call of ``work``. The results are per step.
    var stepCount = 1
    let work: () -> Void

    // MARK: - Methods
    func run(for duration: Duration) -> PerformanceReport.Scenario {
        let clock = ContinuousClock()
        // The first calls fill caches and are slower. They also tell how many calls make one sample: reading the clock
        // needs some nanoseconds, which must not matter compared with the work.
        work()
        let callsPerSample = max(1, Int((.milliseconds(1) / clock.measure(work)).rounded(.up)))

        var samples = Samples(capacity: 10000)
        let end = clock.now + duration
        // A slow benchmark still needs a few samples for a meaningful median.
        while clock.now < end || samples.count < 10 {
            let time = clock.measure {
                for _ in 0 ..< callsPerSample {
                    work()
                }
            }
            samples.append(time / .microseconds(callsPerSample * stepCount))
        }
        let bytesPerMicrosecond = Double(byteCount) / Double(stepCount) / samples.median
        return PerformanceReport.Scenario(id: id, title: title, metrics: [
            .tracked("time.median", "Median", samples.median, .microseconds),
            .informative("time.p95", "95 %", samples.percentile(95), .microseconds),
            .informative("throughput", "Throughput", bytesPerMicrosecond, .megabytesPerSecond),
        ])
    }
}

extension Benchmark {
    // MARK: - Public Properties
    /// All benchmarks. They cover parsing. The Performance Lab of the sample app measures layout and scrolling.
    static var all: [Benchmark] {
        var generator = DocumentGenerator()
        return [parsingReplies]
            + TestDocument.allCases.map { parsing(id: $0.rawValue, title: $0.title, source: $0.source) }
            + [
                parsing(id: "generated-1mb", title: "Generated, 1 MB", source: generator.document(minimumBytes: 1_000_000)),
                parsing(id: "generated-5mb", title: "Generated, 5 MB", source: generator.document(minimumBytes: 5_000_000)),
                parsing(id: "long-list", title: "List with 5,000 items", source: generator.longList(itemCount: 5000)),
                streaming,
            ]
    }

    // MARK: - Private Properties
    private static var parsingReplies: Benchmark {
        let replies = TestDocument.chatReplies
        return Benchmark(
            id: "parse-chat-replies",
            title: "Parse: Short Replies (per reply)",
            byteCount: replies.reduce(0) { $0 + $1.utf8.count },
            stepCount: replies.count,
        ) {
            for reply in replies {
                keep(MarkdownDocument(parsing: reply))
            }
        }
    }

    /// An answer that grows from nothing to 20 KB and is parsed again after every 200 characters.
    ///
    /// This is what a chat has to do without incremental parsing, so it shows what that improves.
    private static var streaming: Benchmark {
        let answer = TestDocument.longAnswer.source
        let prefixes = stride(from: 200, through: answer.count, by: 200).map { String(answer.prefix($0)) }
        return Benchmark(
            id: "stream-long-answer",
            title: "Stream: Long Answer (per update)",
            byteCount: prefixes.reduce(0) { $0 + $1.utf8.count },
            stepCount: prefixes.count,
        ) {
            for prefix in prefixes {
                keep(MarkdownDocument(parsing: prefix))
            }
        }
    }

    // MARK: - Methods
    private static func parsing(id: String, title: String, source: String) -> Benchmark {
        Benchmark(id: "parse-\(id)", title: "Parse: \(title)", byteCount: source.utf8.count) {
            keep(MarkdownDocument(parsing: source))
        }
    }
}

/// Keeps the compiler from removing work whose result is not used.
@inline(never)
private func keep(_: MarkdownDocument) {}
