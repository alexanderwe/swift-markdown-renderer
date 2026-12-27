/// The arguments the app understands.
///
/// - `-perf-run <path or stdout>` runs all performance scenarios, writes the report and quits.
/// - `-screen <name>` opens a screen, for example to take screenshots with a script.
struct LaunchOptions {
    enum Output: Equatable {
        case standardOutput
        case file(String)
    }

    let performanceOutput: Output?
    let screen: Screen?

    init(arguments: [String]) {
        performanceOutput = Self.value(of: "-perf-run", in: arguments).map { $0 == "stdout" ? .standardOutput : .file($0) }
        screen = Self.value(of: "-screen", in: arguments).flatMap(Screen.init(rawValue:))
    }

    private static func value(of name: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: name) else { return nil }
        return arguments.dropFirst(index + 1).first
    }
}
