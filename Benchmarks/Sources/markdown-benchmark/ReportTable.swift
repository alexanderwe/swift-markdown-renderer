import Foundation

/// Formats reports for a terminal.
enum ReportTable {
    static func table(for report: PerformanceReport) -> String {
        var sections = [header(for: report)]
        // All benchmarks have the same metrics, so one line for each of them is enough. The lab has many different ones.
        let titles = report.scenarios.first?.metrics.map(\.title) ?? []
        if report.scenarios.allSatisfy({ $0.metrics.map(\.title) == titles }) {
            sections.append(aligned([["Benchmark"] + titles] + report.scenarios.map { scenario in
                [scenario.title] + scenario.metrics.map(\.formattedValue)
            }))
        } else {
            sections += report.scenarios.map { scenario in
                scenario.title + "\n" + aligned(scenario.metrics.map { [$0.title, $0.formattedValue] })
            }
        }
        return sections.joined(separator: "\n\n")
    }

    static func table(
        for comparison: ReportComparison,
        baseline: PerformanceReport,
        current: PerformanceReport,
        tolerance: Double,
    ) -> String {
        let rows = comparison.changes.map { change in
            [
                change.id,
                change.baseline.formattedValue,
                change.metric.formattedValue,
                change.relativeChange.map(percentage) ?? "–",
                change.isRegression ? "slower" : "",
            ]
        }
        var lines = [
            header(for: current),
            "",
            aligned([["Metric", "Baseline", "Current", "Change", ""]] + rows),
            "",
        ]
        if baseline.environment.osVersion != current.environment.osVersion {
            lines.append("""
            Note: the baseline was measured with version \(baseline.environment.osVersion) of the system, and this report \
            with \(current.environment.osVersion).
            """)
        }
        lines += comparison.missing.map { "Missing: \($0) is part of the baseline, but was not measured." }
        lines.append(
            comparison.hasPassed
                ? "Passed: no value is more than \(Int(tolerance * 100)) % higher than the baseline."
                : "Failed. Regressions: \(comparison.regressions.count), missing values: \(comparison.missing.count).",
        )
        return lines.joined(separator: "\n")
    }

    private static func header(for report: PerformanceReport) -> String {
        let environment = report.environment
        let renderer = environment.renderer.map { ", \($0) renderer" } ?? ""
        return "\(environment.deviceClass), \(environment.osVersion), \(environment.configuration.rawValue) build\(renderer)"
    }

    private static func percentage(_ value: Double) -> String {
        value
            .formatted(
                .percent.precision(.fractionLength(0)).sign(strategy: .always(includingZero: false))
                    .locale(Locale(identifier: "en_US")),
            )
    }

    /// Aligns the first column to the left and all others to the right.
    private static func aligned(_ rows: [[String]]) -> String {
        let columnCount = rows.map(\.count).max() ?? 0
        let widths = (0 ..< columnCount).map { column in
            rows.map { column < $0.count ? $0[column].count : 0 }.max() ?? 0
        }
        return rows.map { row in
            row.enumerated().map { column, text in
                let padding = String(repeating: " ", count: widths[column] - text.count)
                return column == 0 ? text + padding : padding + text
            }
            .joined(separator: "  ")
        }
        .joined(separator: "\n")
    }
}
