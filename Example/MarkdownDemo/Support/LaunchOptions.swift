/// The arguments the app understands.
///
/// - `-perf-run <path or stdout>` runs all performance scenarios, writes the report and quits.
/// - `-perf-scenarios <names>` limits such a run to some scenarios, for example `first-display,control`.
/// - `-perf-highlighting off` leaves the code in the Performance Lab in one color, to compare both.
/// - `-screen <name>` opens a screen, for example to take screenshots with a script.
/// - `-page <name>` opens a page of the gallery.
/// - `-query <text>` looks for a text on the screen `find`.
struct LaunchOptions {
    enum Output: Equatable {
        case standardOutput
        case file(String)
    }

    static let highlightsCode = LaunchArguments.value(of: "-perf-highlighting") != "off"

    let performanceOutput = LaunchArguments.value(of: "-perf-run").map { $0 == "stdout" ? Output.standardOutput : .file($0) }
    let performanceScenarios = LaunchArguments.value(of: "-perf-scenarios").map { names in
        let names = names.split(separator: ",").map(String.init)
        return PerformanceScenario.all.filter { names.contains($0.id) }
    } ?? PerformanceScenario.all
    let screen = LaunchArguments.value(of: "-screen").flatMap(Screen.init(rawValue:))
}
