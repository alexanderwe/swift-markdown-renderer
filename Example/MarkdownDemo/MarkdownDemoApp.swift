import MarkdownRenderer
import SwiftUI

/// A sample app that shows every feature of the library on its own screen and measures its performance.
///
/// A good place to start reading:
/// - ``Screen`` lists the screens.
/// - ``ChatScreen`` shows a streaming answer, which is what the library is made for.
/// - ``PerformanceRunner`` contains the scenarios of the Performance Lab.
@main
struct MarkdownDemoApp: App {
    // MARK: - Private Properties
    private let launchOptions = LaunchOptions()

    // MARK: - Subviews
    var body: some Scene {
        WindowGroup {
            Group {
                if let output = launchOptions.performanceOutput {
                    UnattendedRunView(output: output, scenarios: launchOptions.performanceScenarios)
                } else {
                    ContentView(initialScreen: launchOptions.screen)
                }
            }
            // All texts belong to the app, so their links can lead anywhere.
            .markdownAllowsOpeningLinks()
        }
        #if os(macOS)
        .defaultSize(width: 1000, height: 760)
        #endif
        #if os(macOS) || os(iOS)
        .commands { InspectorCommands() }
        #endif
    }
}
