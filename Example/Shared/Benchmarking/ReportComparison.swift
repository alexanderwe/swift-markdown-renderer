/// Compares a report with an earlier one.
struct ReportComparison: Sendable {
    /// The reasons two reports must not be compared.
    ///
    /// A number from another device or an unoptimized build looks like a regression or an improvement but is neither.
    enum Refusal: Error, Equatable, CustomStringConvertible {
        case debugBuild
        case differentVersions(baseline: Int, current: Int)
        case differentTools
        case differentDevices(baseline: String, current: String)
        case differentRenderers(baseline: String, current: String)
        case differentRefreshRates(baseline: Double, current: Double)

        var description: String {
            switch self {
            case .debugBuild:
                "Debug builds are not optimized, so their results cannot be compared. Use a Release build."
            case let .differentVersions(baseline, current):
                "The reports use different formats: version \(baseline) and version \(current)."
            case .differentTools:
                "One report comes from the Performance Lab and the other one from the benchmarks."
            case let .differentDevices(baseline, current):
                "The reports come from different devices: \(baseline) and \(current)."
            case let .differentRenderers(baseline, current):
                "The reports were made with different renderers: \(baseline) and \(current)."
            case let .differentRefreshRates(baseline, current):
                "The screens had different refresh rates: \(Int(baseline)) and \(Int(current)) frames per second."
            }
        }
    }

    struct Change: Sendable, Identifiable {
        let scenario: String
        let metric: PerformanceReport.Metric
        let baseline: PerformanceReport.Metric

        /// Whether the value got worse by more than the tolerance.
        let isRegression: Bool

        var id: String { "\(scenario)/\(metric.id)" }

        /// The relative difference, or `nil` if the baseline is zero.
        var relativeChange: Double? {
            baseline.value == 0 ? nil : metric.value / baseline.value - 1
        }
    }

    // MARK: - Public Properties
    let changes: [Change]

    /// Tracked metrics of the baseline that the current report lacks. They count as a failure, because a scenario that
    /// stopped working would otherwise go unnoticed.
    let missing: [String]

    var regressions: [Change] { changes.filter(\.isRegression) }
    var hasPassed: Bool { regressions.isEmpty && missing.isEmpty }

    // MARK: - Initializers
    /// Compares two reports.
    ///
    /// - Parameter tolerance: The share by which a value may be higher than the baseline, for example `0.15` for 15 %.
    init(baseline: PerformanceReport, current: PerformanceReport, tolerance: Double) throws(Refusal) {
        try Self.checkComparability(baseline: baseline, current: current)

        let currentScenarios = Dictionary(current.scenarios.map { ($0.id, $0) }) { first, _ in first }
        var changes: [Change] = []
        var missing: [String] = []
        for scenario in baseline.scenarios {
            for old in scenario.metrics where old.isTracked {
                guard let new = currentScenarios[scenario.id]?.metrics.first(where: { $0.id == old.id }) else {
                    missing.append("\(scenario.id)/\(old.id)")
                    continue
                }
                let limit = max(old.value * (1 + tolerance), old.value + old.unit.noiseFloor)
                changes.append(Change(scenario: scenario.id, metric: new, baseline: old, isRegression: new.value > limit))
            }
        }
        self.changes = changes
        self.missing = missing
    }

    // MARK: - Methods
    private static func checkComparability(
        baseline: PerformanceReport,
        current: PerformanceReport,
    ) throws(Refusal) {
        let old = baseline.environment
        let new = current.environment
        guard baseline.version == current.version else {
            throw .differentVersions(baseline: baseline.version, current: current.version)
        }
        guard baseline.tool == current.tool else { throw .differentTools }
        guard old.configuration == .release, new.configuration == .release else { throw .debugBuild }
        guard old.deviceClass == new.deviceClass else {
            throw .differentDevices(baseline: old.deviceClass, current: new.deviceClass)
        }
        guard old.renderer == new.renderer else {
            throw .differentRenderers(baseline: old.renderer ?? "none", current: new.renderer ?? "none")
        }
        // The reported rate varies slightly around the nominal one.
        if let old = old.framesPerSecond, let new = new.framesPerSecond, abs(old - new) > 2 {
            throw .differentRefreshRates(baseline: old, current: new)
        }
    }
}
