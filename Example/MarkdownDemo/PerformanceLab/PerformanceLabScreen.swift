import SwiftUI

/// Runs the scenarios and shows what happens while they run.
struct PerformanceLabScreen: View {
    @State private var runner = PerformanceRunner(showsLiveDisplay: true)

    /// The scenarios that are running at the moment.
    @State private var scenarios: [PerformanceScenario] = []
    @State private var report: PerformanceReport?
    @State private var isShowingResults = false

    var body: some View {
        Group {
            if scenarios.isEmpty {
                overview
            } else {
                PerformanceStageView(runner: runner)
                    .overlay(alignment: .bottom) {
                        LiveDisplay(runner: runner) { scenarios = [] }
                    }
            }
        }
        .navigationTitle(Screen.performance.title)
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                if scenarios.isEmpty {
                    Button("Run All", systemImage: "play.fill") { scenarios = PerformanceScenario.all }
                } else {
                    Button("Stop", systemImage: "stop.fill") { scenarios = [] }
                }
            }
        }
        .navigationDestination(isPresented: $isShowingResults) {
            if let report {
                PerformanceResultsScreen(report: report)
            }
        }
        .task(id: scenarios) {
            guard !scenarios.isEmpty else { return }
            let result = await runner.run(scenarios)
            guard !Task.isCancelled else { return }
            report = result
            scenarios = []
            isShowingResults = true
        }
    }

    private var overview: some View {
        List {
            Section {
                notes
            } footer: {
                Text("A full run takes about a minute. Do not touch the device until it has finished.")
            }
            if report != nil {
                Section {
                    Button("Show Last Results", systemImage: "list.bullet.rectangle") { isShowingResults = true }
                }
            }
            Section("Scenarios") {
                ForEach(PerformanceScenario.all) { scenario in
                    Button { scenarios = [scenario] } label: {
                        ScenarioRow(scenario: scenario)
                    }
                    #if !os(tvOS)
                    .buttonStyle(.plain)
                    #endif
                    .accessibilityHint("Runs only this scenario")
                }
            }
        }
    }

    private var notes: some View {
        Group {
            if PreviewRenderer.kind == .placeholder {
                Label("All results are for the placeholder, not for the renderer.", systemImage: "hammer")
            }
            if PerformanceReport.Environment.current().configuration == .debug {
                Label("This is a Debug build. Its results are slower and cannot be compared.", systemImage: "ladybug")
            }
            if PerformanceReport.Environment.current().isSimulator {
                Label(
                    "The simulator uses the processor of the Mac. Only a real device tells how fast it is.",
                    systemImage: "macbook.and.iphone",
                )
            }
        }
        .font(.callout)
    }
}

private struct ScenarioRow: View {
    let scenario: PerformanceScenario

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(scenario.title)
                Text(scenario.explanation)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "play.circle")
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
        }
        .contentShape(.rect)
    }
}

#Preview {
    NavigationStack { PerformanceLabScreen() }
}
