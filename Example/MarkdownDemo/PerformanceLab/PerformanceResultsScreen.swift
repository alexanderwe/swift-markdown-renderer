import os
import SwiftUI

/// Shows a report and compares it with the baseline that was saved before.
struct PerformanceResultsScreen: View {
    // MARK: - State Properties
    @State private var exportedFile: URL?
    @State private var baseline: PerformanceReport?

    // MARK: - Public Properties
    let report: PerformanceReport

    // MARK: - Private Properties
    private let store = ReportStore()

    // MARK: - Subviews
    var body: some View {
        List {
            ReportSections(report: report, baseline: baseline)
        }
        .navigationTitle("Results")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Save as Baseline", systemImage: "flag", action: saveBaseline)
                #if !os(tvOS)
                if let exportedFile {
                    ShareLink("Export JSON", item: exportedFile)
                }
                #endif
            }
        }
        .task {
            baseline = store.loadBaseline()
            exportedFile = store.exportedFile(for: report)
        }
    }

    // MARK: - Methods
    private func saveBaseline() {
        do {
            try store.saveBaseline(report)
            baseline = report
        } catch {
            Signpost.logger.error("\(error)")
        }
    }
}

/// Lists the results. If there is a baseline, every tracked value shows how much it changed.
private struct ReportSections: View {
    // MARK: - Public Properties
    let report: PerformanceReport
    let baseline: PerformanceReport?

    // MARK: - Private Properties
    private var comparison: Result<ReportComparison, ReportComparison.Refusal>? {
        guard let baseline else { return nil }
        return Result { () throws(ReportComparison.Refusal) in
            try ReportComparison(baseline: baseline, current: report, tolerance: 0.15)
        }
    }

    // MARK: - Subviews
    var body: some View {
        let comparison = comparison
        Section("Results") {
            LabeledContent("Renderer", value: report.environment.renderer ?? "none")
            LabeledContent("Device", value: report.environment.deviceClass)
            LabeledContent("Build", value: report.environment.configuration.rawValue)
            LabeledContent("Duration", value: Duration.seconds(report.duration).formatted(.units(width: .abbreviated)))
            if case let .failure(refusal) = comparison {
                Label("Not compared with the baseline. \(refusal.description)", systemImage: "exclamationmark.triangle")
            }
        }
        ForEach(report.scenarios) { scenario in
            Section(scenario.title) {
                if let note = scenario.note {
                    Label(note, systemImage: "exclamationmark.triangle")
                }
                ForEach(scenario.metrics) { metric in
                    MetricRow(metric: metric, change: change(of: metric, in: scenario, comparison: comparison))
                }
            }
        }
    }

    // MARK: - Methods
    private func change(
        of metric: PerformanceReport.Metric,
        in scenario: PerformanceReport.Scenario,
        comparison: Result<ReportComparison, ReportComparison.Refusal>?,
    ) -> ReportComparison.Change? {
        guard case let .success(comparison) = comparison else { return nil }
        return comparison.changes.first { $0.scenario == scenario.id && $0.metric.id == metric.id }
    }
}

private struct MetricRow: View {
    // MARK: - Public Properties
    let metric: PerformanceReport.Metric
    let change: ReportComparison.Change?

    // MARK: - Subviews
    var body: some View {
        LabeledContent(metric.title) {
            HStack {
                if let change, let relativeChange = change.relativeChange {
                    Text(relativeChange, format: .percent.precision(.fractionLength(0)).sign(strategy: .always()))
                        .foregroundStyle(change.isRegression ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
                }
                Text(metric.formattedValue)
                    .monospacedDigit()
            }
        }
    }
}
