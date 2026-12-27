import Foundation

/// Measures the parts of the library that need no screen.
///
/// The exit code is 0 on success, 1 if a comparison found a regression and 2 if something else went wrong.
@main
struct MarkdownBenchmark {
    private enum Failure: Error, CustomStringConvertible {
        case usage(Command.UsageError)
        case storage(PerformanceReport.StorageError)
        case refusal(ReportComparison.Refusal)

        var description: String {
            switch self {
            case let .usage(error): "\(error)"
            case let .storage(error): "\(error)"
            case let .refusal(error): "\(error)"
            }
        }
    }

    static func main() {
        do throws(Failure) {
            let hasPassed = try run(command())
            exit(hasPassed ? 0 : 1)
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(2)
        }
    }

    private static func command() throws(Failure) -> Command {
        do {
            return try Command(arguments: Array(CommandLine.arguments.dropFirst()))
        } catch {
            throw .usage(error)
        }
    }

    /// Runs a command and returns whether it found no regression.
    private static func run(_ command: Command) throws(Failure) -> Bool {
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
            let current = if let currentPath { try report(at: currentPath) } else { try measure(Command.RunOptions()) }
            let comparison = try compare(baseline, with: current, tolerance: tolerance)
            write(ReportTable.table(for: comparison, baseline: baseline, current: current, tolerance: tolerance))
            return comparison.hasPassed
        }
    }

    private static func measure(_ options: Command.RunOptions) throws(Failure) -> PerformanceReport {
        let benchmarks = Benchmark.all.filter { options.filter.isEmpty || $0.id.contains(options.filter) }
        guard !benchmarks.isEmpty else { throw .usage(Command.UsageError("No benchmark contains “\(options.filter)”.")) }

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
            try save(report, to: path)
        }
        return report
    }

    private static func compare(
        _ baseline: PerformanceReport,
        with current: PerformanceReport,
        tolerance: Double,
    ) throws(Failure) -> ReportComparison {
        do {
            return try ReportComparison(baseline: baseline, current: current, tolerance: tolerance)
        } catch {
            throw .refusal(error)
        }
    }

    private static func report(at path: String) throws(Failure) -> PerformanceReport {
        do {
            return try PerformanceReport.read(from: URL(filePath: path))
        } catch {
            throw .storage(error)
        }
    }

    private static func save(_ report: PerformanceReport, to path: String) throws(Failure) {
        do {
            if path == Command.standardOutput {
                try report.write(to: .standardOutput)
            } else {
                try report.write(to: URL(filePath: path))
            }
        } catch {
            throw .storage(error)
        }
    }

    private static func write(_ text: String) {
        FileHandle.standardOutput.write(Data("\(text)\n".utf8))
    }
}
