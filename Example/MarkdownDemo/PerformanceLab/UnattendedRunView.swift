import os
import SwiftUI

/// Runs all scenarios without any interaction, writes the report and quits the app.
///
/// The exit code is 0 for a complete report, 1 if it could not be written and 2 if a scenario failed.
struct UnattendedRunView: View {
    let output: LaunchOptions.Output

    @State private var runner = PerformanceRunner(showsLiveDisplay: false)

    var body: some View {
        PerformanceStageView(runner: runner)
            .task {
                await prepareWindow()
                let report = await runner.run(PerformanceScenario.all)
                do {
                    try write(report)
                } catch {
                    Signpost.logger.error("The report could not be written: \(error)")
                    FileHandle.standardError.write(Data("The report could not be written: \(error)\n".utf8))
                    exit(1)
                }
                exit(report.scenarios.contains { $0.note != nil } ? 2 : 0)
            }
    }

    private func write(_ report: PerformanceReport) throws {
        let data = try report.encoded()
        switch output {
        case .standardOutput:
            try FileHandle.standardOutput.write(contentsOf: data)
        case let .file(path):
            #if os(macOS)
            let directory = URL.currentDirectory()
            #else
            // A path without a leading slash ends up in a folder that can be copied from a device.
            let directory = URL.documentsDirectory
            #endif
            try data.write(to: URL(filePath: path, relativeTo: directory))
        }
    }

    private func prepareWindow() async {
        #if os(macOS)
        // A window that is covered by another one gets no frames.
        while !NSApp.windows.contains(where: \.isVisible) {
            try? await Task.sleep(for: .milliseconds(50))
        }
        for window in NSApp.windows {
            window.level = .floating
            window.orderFrontRegardless()
        }
        #else
        // The screen of an iPhone would turn off before the run has finished.
        UIApplication.shared.isIdleTimerDisabled = true
        #endif
    }
}
