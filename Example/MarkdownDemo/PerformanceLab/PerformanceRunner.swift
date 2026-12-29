import Foundation
@_spi(Diagnostics) import MarkdownRenderer
import Observation
import os

/// Runs the scenarios and collects their results.
///
/// `Example/README.md` explains how every number is measured and what it does not tell.
@MainActor
@Observable
final class PerformanceRunner {
    enum Failure: String, Error {
        case noFrames = "There were no frames. The window has to be visible and the screen unlocked during the whole run."
        case timeout = "Nothing was displayed within 30 seconds."
        case blankScreen = "Most of the screen was empty, so the measured times mean nothing."
        case notScrollable = "The content did not become scrollable."
        case cancelled = "The run was cancelled."
    }

    /// Values for people who watch a run.
    struct LiveValues {
        var framesPerSecond: Double
        var mainThreadTime: Double
        var longestFrame: Double
        var missedFrames: Int
        var hitchRatio: Double
        var memory: Double
    }

    // MARK: - Public Properties
    var stage = PerformanceStage.empty
    private(set) var currentScenario: PerformanceScenario?
    private(set) var liveValues: LiveValues?

    let showsLiveDisplay: Bool

    /// Lays out a document for the stage without showing it.
    @ObservationIgnored var prepare: ((MarkdownDocument) async -> Void)?
    @ObservationIgnored let probe = ContentProbe()
    @ObservationIgnored let mainThread = MainThreadMonitor()

    // MARK: - Private Properties
    /// The refresh rate that was measured last.
    @ObservationIgnored private var framesPerSecond: Double?

    /// Increased for every generated document. Showing the same text again would only measure the cache of the renderer.
    @ObservationIgnored private var nextSeed: UInt64 = 1

    // MARK: - Initializers
    init(showsLiveDisplay: Bool) {
        self.showsLiveDisplay = showsLiveDisplay
    }

    // MARK: - Methods
    /// Runs the scenarios one after the other.
    func run(_ scenarios: [PerformanceScenario]) async -> PerformanceReport {
        let start = Date.now
        let activity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated, .latencyCritical, .idleDisplaySleepDisabled],
            reason: "Measuring performance",
        )
        mainThread.start()
        defer {
            mainThread.stop()
            ProcessInfo.processInfo.endActivity(activity)
            currentScenario = nil
            liveValues = nil
        }

        var results: [PerformanceReport.Scenario] = []
        for scenario in scenarios where !Task.isCancelled {
            currentScenario = scenario
            liveValues = nil
            await settle(for: .milliseconds(500))
            await results.append(run(scenario))
            stage = .empty
        }
        return PerformanceReport(
            tool: .performanceLab,
            date: start,
            duration: Date.now.timeIntervalSince(start),
            environment: .current(
                renderer: "real",
                framesPerSecond: framesPerSecond,
                showsLiveDisplay: showsLiveDisplay,
            ),
            scenarios: results,
        )
    }

    private func run(_ scenario: PerformanceScenario) async -> PerformanceReport.Scenario {
        let signposter = Signpost.signposter
        let interval = signposter.beginInterval("Scenario", id: signposter.makeSignpostID(), "\(scenario.id)")
        defer { signposter.endInterval("Scenario", interval) }

        let cache = MarkdownDiagnostics.cacheStatistics
        var result = PerformanceReport.Scenario(id: scenario.id, title: scenario.title, metrics: [])
        do {
            result.metrics = try await measure(scenario)
        } catch {
            result.note = error.rawValue
        }
        let current = MarkdownDiagnostics.cacheStatistics
        result.metrics += [
            .informative("cache.hits", "Reused layouts", Double(current.hits - cache.hits), .count),
            .informative("cache.misses", "New layouts", Double(current.misses - cache.misses), .count),
        ]
        return result
    }
}

// MARK: - Measuring
extension PerformanceRunner {
    /// Records frames for a fixed time, so that a slow renderer cannot extend the run.
    ///
    /// - Returns: The largest empty area right after the last frame, as a share of the screen height.
    @discardableResult
    func record(
        with recorder: FrameRecorder,
        seconds: Double,
        onFrame: @escaping (Double) -> Void,
    ) async throws(Failure) -> Double {
        let frameCount = recorder.recording.frameTimes.count
        let isRunning = recorder.resume { [weak self] elapsed in
            onFrame(elapsed)
            self?.updateLiveValues(with: recorder)
        }
        defer { recorder.pause() }
        guard isRunning else { throw .noFrames }
        do {
            try await Task.sleep(for: .seconds(seconds))
        } catch {
            throw .cancelled
        }
        recorder.pause()
        guard recorder.recording.frameTimes.count > frameCount else { throw .noFrames }
        return try checkedScreenContent()
    }

    /// Returns the largest empty area and fails if it covers most of the screen.
    @discardableResult
    func checkedScreenContent() throws(Failure) -> Double {
        guard ScreenContent.isWindowVisible else { throw .noFrames }
        let gap = ScreenContent.largestGap() ?? 1
        guard gap < 0.6 else { throw .blankScreen }
        return gap
    }

    func frameMetrics(_ recording: FrameRecording, startMemory: Double) -> [PerformanceReport.Metric] {
        framesPerSecond = (1 / recording.shortestDeadline).rounded()
        return [
            .informative("frame.median", "Frame time, median", recording.frameTimes.median, .milliseconds),
            .tracked("frame.p99", "Frame time, 99 %", recording.frameTimes.percentile(99), .milliseconds),
            .informative("frame.max", "Frame time, longest", recording.frameTimes.maximum, .milliseconds),
            .informative("frame.missed", "Missed frames", Double(recording.missedFrames), .count),
            .tracked("hitch.ratio", "Hitch time per second", recording.hitchRatio, .millisecondsPerSecond),
            .tracked("mainThread.median", "Main thread per frame, median", recording.mainThreadTimes.median, .milliseconds),
            .tracked("mainThread.p95", "Main thread per frame, 95 %", recording.mainThreadTimes.percentile(95), .milliseconds),
        ] + memoryMetrics(start: startMemory, peak: recording.peakMemory)
    }

    func memoryMetrics(start: Double, peak: Double) -> [PerformanceReport.Metric] {
        [
            .tracked("memory.peak", "Memory, highest", peak, .megabytes),
            .informative("memory.growth", "Memory, growth", max(peak - start, 0), .megabytes),
        ]
    }

    func nextDocument(bytes: Int) async -> String {
        nextSeed += 1
        return await Self.generateDocument(bytes: bytes, seed: nextSeed)
    }

    @concurrent
    private static func generateDocument(bytes: Int, seed: UInt64) async -> String {
        var generator = DocumentGenerator(seed: seed)
        return generator.document(minimumBytes: bytes)
    }

    /// Waits until work left over from the previous step has finished. A cancelled run does not wait.
    func settle(for duration: Duration) async {
        try? await Task.sleep(for: duration)
    }

    /// Updates the numbers on the screen twice per second. More often, they would show up in the results.
    private func updateLiveValues(with recorder: FrameRecorder) {
        let recording = recorder.recording
        guard showsLiveDisplay else { return }
        let window = Int(0.5 / recording.shortestDeadline)
        guard window > 0, recording.frameTimes.count.isMultiple(of: window) else { return }
        let frames = recording.frameTimes.values.suffix(window)
        let mainThreadTimes = recording.mainThreadTimes.values.suffix(window)
        liveValues = LiveValues(
            framesPerSecond: Double(frames.count) / frames.reduce(0, +) * 1000,
            mainThreadTime: mainThreadTimes.reduce(0, +) / Double(mainThreadTimes.count),
            longestFrame: frames.max() ?? 0,
            missedFrames: recording.missedFrames,
            hitchRatio: recording.hitchRatio,
            memory: memoryFootprint(),
        )
    }
}
