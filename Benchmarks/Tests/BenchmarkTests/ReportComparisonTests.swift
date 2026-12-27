import Foundation
import Testing
@testable import markdown_benchmark

struct ReportComparisonTests {
    @Test
    func acceptsValuesWithinTheTolerance() throws {
        let comparison = try ReportComparison(baseline: report(value: 100), current: report(value: 114), tolerance: 0.15)
        #expect(comparison.hasPassed)
        #expect(comparison.changes.count == 1)
    }

    @Test
    func findsRegression() throws {
        let comparison = try ReportComparison(baseline: report(value: 100), current: report(value: 116), tolerance: 0.15)
        #expect(comparison.regressions.map(\.id) == ["scenario/time"])
        #expect(!comparison.hasPassed)
    }

    @Test
    func ignoresNoiseInTinyValues() throws {
        // Ten times slower, but the difference is only 0.09 ms.
        let comparison = try ReportComparison(baseline: report(value: 0.01), current: report(value: 0.1), tolerance: 0.15)
        #expect(comparison.hasPassed)
    }

    @Test
    func ignoresValuesThatAreNotTracked() throws {
        let baseline = report(value: 1, isTracked: false)
        let comparison = try ReportComparison(baseline: baseline, current: report(value: 100), tolerance: 0.15)
        #expect(comparison.changes.isEmpty)
    }

    @Test
    func failsIfScenarioIsMissing() throws {
        var current = report(value: 100)
        current.scenarios = []
        let comparison = try ReportComparison(baseline: report(value: 100), current: current, tolerance: 0.15)
        #expect(comparison.missing == ["scenario/time"])
        #expect(!comparison.hasPassed)
    }

    @Test
    func refusesDebugBuilds() {
        var debug = report(value: 100)
        debug.environment.configuration = .debug
        expectRefusal(.debugBuild, baseline: debug, current: report(value: 100))
        expectRefusal(.debugBuild, baseline: report(value: 100), current: debug)
    }

    @Test
    func refusesDifferentDevices() {
        var other = report(value: 100)
        other.environment.device = "Mac1,2"
        expectRefusal(
            .differentDevices(baseline: "macOS on Mac1,1", current: "macOS on Mac1,2"),
            baseline: report(value: 100),
            current: other,
        )
    }

    @Test
    func refusesSimulatorAgainstDevice() {
        var simulator = report(value: 100)
        simulator.environment.isSimulator = true
        simulator.environment.simulatorHost = "Mac1,1"
        #expect(throws: ReportComparison.Refusal.self) {
            try ReportComparison(baseline: report(value: 100), current: simulator, tolerance: 0.15)
        }
    }

    @Test
    func refusesPlaceholderAgainstRealRenderer() {
        var placeholder = report(value: 100)
        placeholder.environment.renderer = "placeholder"
        var real = report(value: 100)
        real.environment.renderer = "real"
        expectRefusal(.differentRenderers(baseline: "placeholder", current: "real"), baseline: placeholder, current: real)
    }

    @Test
    func refusesDifferentRefreshRates() {
        var slow = report(value: 100)
        slow.environment.framesPerSecond = 60
        var fast = report(value: 100)
        fast.environment.framesPerSecond = 120
        expectRefusal(.differentRefreshRates(baseline: 60, current: 120), baseline: slow, current: fast)
    }

    @Test
    func refusesOtherToolAndVersion() {
        var lab = report(value: 100)
        lab.tool = .performanceLab
        expectRefusal(.differentTools, baseline: report(value: 100), current: lab)

        var old = report(value: 100)
        old.version = 0
        expectRefusal(.differentVersions(baseline: 0, current: 1), baseline: old, current: report(value: 100))
    }

    @Test
    func reportSurvivesEncoding() throws {
        let report = report(value: 12.5)
        #expect(try PerformanceReport.decoded(from: report.encoded()) == report)
    }

    private func expectRefusal(
        _ refusal: ReportComparison.Refusal,
        baseline: PerformanceReport,
        current: PerformanceReport,
        sourceLocation: SourceLocation = #_sourceLocation,
    ) {
        #expect(throws: refusal, sourceLocation: sourceLocation) {
            try ReportComparison(baseline: baseline, current: current, tolerance: 0.15)
        }
    }

    private func report(value: Double, isTracked: Bool = true) -> PerformanceReport {
        PerformanceReport(
            tool: .benchmark,
            date: Date(timeIntervalSince1970: 0),
            duration: 1,
            environment: PerformanceReport.Environment(
                platform: "macOS",
                device: "Mac1,1",
                isSimulator: false,
                osVersion: "26.0.0",
                configuration: .release,
                showsLiveDisplay: false,
            ),
            scenarios: [
                PerformanceReport.Scenario(id: "scenario", title: "Scenario", metrics: [
                    PerformanceReport.Metric(id: "time", title: "Time", value: value, unit: .milliseconds, isTracked: isTracked),
                ]),
            ],
        )
    }
}
