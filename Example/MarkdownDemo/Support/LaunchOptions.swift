/// The arguments the app understands.
///
/// - `-perf-run <path or stdout>` runs all performance scenarios, writes the report and quits.
/// - `-screen <name>` opens a screen, for example to take screenshots with a script.
/// - `-page <name>` opens a page of the gallery.
struct LaunchOptions {
    enum Output: Equatable {
        case standardOutput
        case file(String)
    }

    let performanceOutput = LaunchArguments.value(of: "-perf-run").map { $0 == "stdout" ? Output.standardOutput : .file($0) }
    let screen = LaunchArguments.value(of: "-screen").flatMap(Screen.init(rawValue:))
}
