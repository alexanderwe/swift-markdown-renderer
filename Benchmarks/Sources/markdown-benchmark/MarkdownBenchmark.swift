import Foundation

/// Measures the parts of the library that need no screen.
///
/// The exit code is 0 on success, 1 if a comparison found a regression and 2 if something else went wrong.
@main
struct MarkdownBenchmark {
    static func main() {
        do {
            let hasPassed = try run(Command(arguments: Array(CommandLine.arguments.dropFirst())))
            exit(hasPassed ? 0 : 1)
        } catch {
            // Errors of the system only have a readable text in their localized description.
            let isOwnError = error is Command.UsageError || error is ReportComparison.Refusal
            let message = isOwnError ? "\(error)" : error.localizedDescription
            FileHandle.standardError.write(Data("\(message)\n".utf8))
            exit(2)
        }
    }

    /// Runs a command and returns whether it found no regression.
    private static func run(_ command: Command) throws -> Bool {
        switch command {
        case .help:
            write(Command.usage)
            return true
        case let .run(options):
            let report = try measure(options)
            if options.jsonPath != Command.standardOutput {
                write(ReportTable.table(for: report))
            }
            return true
        case let .compare(baselinePath, currentPath, tolerance):
            let baseline = try report(at: baselinePath)
            let current = try currentPath.map(report) ?? measure(Command.RunOptions())
            let comparison = try ReportComparison(baseline: baseline, current: current, tolerance: tolerance)
            write(ReportTable.table(for: comparison, baseline: baseline, current: current, tolerance: tolerance))
            return comparison.hasPassed
        }
    }

    private static func measure(_ options: Command.RunOptions) throws -> PerformanceReport {
        let benchmarks = Benchmark.all.filter { options.filter.isEmpty || $0.id.contains(options.filter) }
        guard !benchmarks.isEmpty else { throw Command.UsageError("No benchmark contains “\(options.filter)”.") }

        let environment = PerformanceReport.Environment.current()
        if environment.configuration == .debug {
            FileHandle.standardError.write(Data("Warning: this is a Debug build. Use “swift run -c release”.\n".utf8))
        }
        let start = Date.now
        let scenarios = benchmarks.map { $0.run(for: .seconds(options.seconds)) }
        let report = PerformanceReport(
            tool: .benchmark,
            date: start,
            duration: Date.now.timeIntervalSince(start),
            environment: environment,
            scenarios: scenarios,
        )
        if let path = options.jsonPath {
            let data = try report.encoded()
            if path == Command.standardOutput {
                FileHandle.standardOutput.write(data)
            } else {
                try data.write(to: URL(filePath: path))
            }
        }
        return report
    }

    private static func report(at path: String) throws -> PerformanceReport {
        try PerformanceReport.decoded(from: Data(contentsOf: URL(filePath: path)))
    }

    private static func write(_ text: String) {
        FileHandle.standardOutput.write(Data("\(text)\n".utf8))
    }
}
