import SwiftUI

/// A sample app that shows every feature of the library on its own screen and measures its performance.
///
/// A good place to start reading:
/// - ``Screen`` lists the screens.
/// - ``MarkdownPreview`` is the view all of them use to show Markdown.
/// - ``PerformanceRunner`` contains the scenarios of the Performance Lab.
@main
struct MarkdownDemoApp: App {
    private let launchOptions = LaunchOptions(arguments: CommandLine.arguments)

    var body: some Scene {
        WindowGroup {
            if let output = launchOptions.performanceOutput {
                UnattendedRunView(output: output)
            } else {
                ContentView(initialScreen: launchOptions.screen)
            }
        }
        #if os(macOS)
        .defaultSize(width: 1000, height: 760)
        #endif
    }
}
