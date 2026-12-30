import Foundation
import os

/// Keeps the baseline of the Performance Lab, so results can be compared on devices without a shell.
struct ReportStore {
    // MARK: - Private Properties
    private static let baselineKey = "performance-baseline"

    // MARK: - Methods
    func loadBaseline() -> PerformanceReport? {
        guard let data = UserDefaults.standard.data(forKey: Self.baselineKey) else { return nil }
        // A baseline of an older version of the app may have a different format. It is useless then.
        return try? PerformanceReport.decoded(from: data)
    }

    func saveBaseline(_ report: PerformanceReport) throws(PerformanceReport.StorageError) {
        try UserDefaults.standard.set(report.encoded(), forKey: Self.baselineKey)
    }

    /// Writes the report to a file that can be shared.
    func exportedFile(for report: PerformanceReport) -> URL? {
        let url = URL.temporaryDirectory.appending(path: "markdown-performance.json")
        do {
            try report.write(to: url)
            return url
        } catch {
            Signpost.logger.error("\(error)")
            return nil
        }
    }
}
