/// What the tool should do.
enum Command: Equatable {
    struct RunOptions: Equatable {
        /// The file for the report, or ``Command/standardOutput``.
        var jsonPath: String?
        var filter = ""

        /// How long every benchmark runs.
        var seconds = 1.0
    }

    struct UsageError: Error, Equatable, CustomStringConvertible {
        // MARK: - Public Properties
        let description: String

        // MARK: - Initializers
        init(_ message: String) {
            description = "\(message)\n\n\(Command.usage)"
        }
    }

    case help
    case run(RunOptions)
    case compare(baseline: String, current: String?, tolerance: Double)

    // MARK: - Public Properties
    static let standardOutput = "-"

    static let usage = """
    markdown-benchmark run [--json <path or ->] [--filter <text>] [--seconds <number>]
        Measures all benchmarks and prints a table. --json writes the report to a file, or only the report to
        the standard output.

    markdown-benchmark compare <baseline.json> [<current.json>] [--tolerance <percent>]
        Compares two reports, or a report with a new run. Reports of the Performance Lab work as well.
        A tracked value may be higher by the tolerance, which is 15 % by default.

    Exit code: 0 for success, 1 for a regression, 2 if something else went wrong.
    """

    // MARK: - Initializers
    init(arguments: [String]) throws(UsageError) {
        var arguments = arguments[...]
        switch arguments.popFirst() {
        case "run", nil:
            var options = RunOptions()
            while let argument = arguments.popFirst() {
                switch argument {
                case "--json": options.jsonPath = try Self.value(of: argument, from: &arguments)
                case "--filter": options.filter = try Self.value(of: argument, from: &arguments)
                case "--seconds": options.seconds = try Self.number(of: argument, from: &arguments)
                default: throw UsageError("Unknown argument “\(argument)”.")
                }
            }
            self = .run(options)
        case "compare":
            var paths: [String] = []
            var tolerance = 15.0
            while let argument = arguments.popFirst() {
                if argument == "--tolerance" {
                    tolerance = try Self.number(of: argument, from: &arguments)
                } else {
                    paths.append(argument)
                }
            }
            guard let baseline = paths.first, paths.count <= 2 else {
                throw UsageError("“compare” needs a baseline and at most one other report.")
            }
            self = .compare(baseline: baseline, current: paths.dropFirst().first, tolerance: tolerance / 100)
        case "help", "--help", "-h":
            self = .help
        case let command?:
            throw UsageError("Unknown command “\(command)”.")
        }
    }

    // MARK: - Methods
    private static func value(of name: String, from arguments: inout ArraySlice<String>) throws(UsageError) -> String {
        guard let value = arguments.popFirst() else { throw UsageError("“\(name)” needs a value.") }
        return value
    }

    private static func number(of name: String, from arguments: inout ArraySlice<String>) throws(UsageError) -> Double {
        guard let number = try Double(value(of: name, from: &arguments)), number > 0 else {
            throw UsageError("“\(name)” needs a number greater than zero.")
        }
        return number
    }
}
