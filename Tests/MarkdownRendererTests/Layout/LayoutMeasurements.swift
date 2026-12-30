#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Measures how long layouts take. Only release builds give meaningful numbers.
///
/// ```sh
/// MARKDOWN_MEASURE=1 swift test -c release -Xswiftc -enable-testing --filter LayoutMeasurements
/// ```
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MARKDOWN_MEASURE"] != nil))
struct LayoutMeasurements {
    // MARK: - Private Properties
    private static let megabyte = TestDocuments.long(paragraphs: 5000)

    /// The memory the system attributes to this process.
    private static var memoryFootprint: Int {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
    }

    // MARK: - Methods
    @Test("Measures the frames of a streaming animation")
    @MainActor
    func measuresTheFramesOfAStreamingAnimation() throws {
        var report: [String] = []
        for (name, source) in [("paragraph", String(repeating: "Some words that arrive. ", count: 40)), (
            "code",
            "```\n\(String(repeating: "let value = compute(1)\n", count: 60))```",
        )] {
            let request = LayoutRequest(source)
            let layout = LayoutEngine.isolated().finishedLayout(request)
            let end = request.document.text.utf16.count
            // 60 tokens per second with 4 characters each, of which those of the last 0.35 seconds are still fading.
            let tokens = (0 ..< 21).map { index in
                Reveal(range: end - 4 * (index + 1) ..< end - 4 * index, appearance: MarkdownStreamingAppearance(opacity: 0.5))
            }
            let everything = [Reveal(range: 0 ..< end, appearance: MarkdownStreamingAppearance(opacity: 0.5))]
            for (kind, reveals) in [("no animation", []), ("21 tokens", tokens), ("everything at once", everything)] {
                _ = TestImage(size: layout.size, scale: 3) { context in
                    var environment = DrawingEnvironment.test
                    environment.reveals = reveals
                    let line = measure("one frame, \(name) of \(end) characters, \(kind)", repetitions: 100) {
                        layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: environment)
                    }
                    report.append(line)
                }
            }
        }
        let long = MarkdownDocument(parsing: Self.megabyte)
        let longer = MarkdownDocument(parsing: Self.megabyte + " more")
        var timeline = RevealTimeline(showing: long, animation: .fade)
        report.append(measure("comparing 1 MB without shared storage", repetitions: 20) {
            timeline.update(to: longer, at: 0)
            timeline.update(to: long, at: 0)
        })
        try write(report)
    }

    @Test("Measures typical layouts")
    func measuresTypicalLayouts() async throws {
        var report: [String] = []
        let message = LayoutRequest(TestDocuments.long(paragraphs: 20))
        report.append(measure("20 paragraphs, empty cache", repetitions: 100) {
            _ = LayoutEngine.isolated().finishedLayout(message)
        })
        let warm = LayoutEngine.isolated()
        _ = warm.finishedLayout(message)
        report.append(measure("20 paragraphs, cached", repetitions: 100) {
            _ = warm.finishedLayout(message)
        })

        let long = LayoutRequest(Self.megabyte)
        report.append("1 MB document: \(Self.megabyte.utf8.count) bytes, \(long.document.segments.count) units")
        report.append(measure("1 MB, parsing", repetitions: 5) {
            _ = MarkdownDocument(parsing: Self.megabyte)
        })
        let style = LayoutCache.shared.resolvedStyle(for: long.style)
        let arranger = DocumentArranger(document: long.document, width: 360, style: style, attachmentSizes: [:])
        report.append(measure("1 MB, preparing the arrangement", repetitions: 10) {
            _ = DocumentArranger(document: long.document, width: 360, style: style, attachmentSizes: [:])
        })
        report.append(measure("1 MB, arranging", repetitions: 10) {
            _ = arranger.arrange()
        })
        report.append(measure("1 MB, estimating", repetitions: 10) {
            let estimator = HeightEstimator(style: style, attachmentSizes: [:])
            for slot in arranger.slots {
                _ = estimator.estimate(slot.key)
            }
        })
        report.append(measure("1 MB, looking up", repetitions: 10) {
            _ = LayoutCache.shared.contents(for: arranger.slots.map(\.key))
        })
        report.append(measure("1 MB, estimates only", repetitions: 10) {
            _ = LayoutEngine.isolated().layout(long, budget: .zero)
        })
        report.append(measure("1 MB, first screen (budget of 4 ms per call)", repetitions: 10) {
            let engine = LayoutEngine.isolated()
            var layout = DocumentLayout.empty
            repeat {
                layout = engine.layout(long, reusing: layout, budget: .milliseconds(4))
            } while layout.units[layout.unitIndices(in: long.visibleRect)].contains { $0.content == nil }
        })
        let clock = ContinuousClock()
        let engine = LayoutEngine.isolated()
        let start = clock.now
        let complete = try await engine.completeLayout(long)
        report.append("1 MB, complete in background: \(format(clock.now - start)), \(engine.cache.statistics)")

        let update = LayoutRequest(Self.megabyte + " and some more text")
        report.append(measure("1 MB, one update", repetitions: 10) {
            _ = LayoutEngine.isolated().finishedLayout(update, reusing: complete)
        })
        let previous = warm.finishedLayout(message)
        let source = message.document.source
        let updates = (1 ... 100).map { LayoutRequest(source + String(repeating: " word", count: $0)) }
        var index = 0
        report.append(measure("20 paragraphs, one update", repetitions: 100) {
            _ = warm.finishedLayout(updates[index], reusing: previous)
            index += 1
        })
        try write(report)
    }

    @Test("Measures the error of estimated heights")
    func measuresTheErrorOfEstimatedHeights() throws {
        var report: [String] = []
        var documents = [("generated", TestDocuments.long(paragraphs: 1000)), ("scripts", TestDocuments.scripts)]
        // Real documents are more telling, so a directory with Markdown files can be given.
        if let directory = ProcessInfo.processInfo.environment["MARKDOWN_CORPUS"] {
            let files = try FileManager.default.contentsOfDirectory(at: URL(filePath: directory), includingPropertiesForKeys: nil)
            for file in files.sorted(by: { $0.path < $1.path }) where file.pathExtension == "md" {
                try documents.append((file.lastPathComponent, String(contentsOf: file, encoding: .utf8)))
            }
        }
        for (name, source) in documents {
            for width in [320.0, 390, 700] {
                let request = LayoutRequest(source, width: width)
                let estimated = LayoutEngine.isolated().layout(request, budget: .zero)
                let real = LayoutEngine.isolated().finishedLayout(request)
                let errors = zip(estimated.units, real.units).map { abs($0.frame.height / max(1, $1.frame.height) - 1) }.sorted()
                let total = estimated.size.height / real.size.height - 1
                let mean = errors.reduce(0, +) / CGFloat(errors.count)
                let ninetieth = errors[errors.count * 9 / 10]
                report.append(String(
                    format: "%@, width %.0f: total %+.1f %%, per unit mean %.1f %%, 90th percentile %.1f %%",
                    name, width, total * 100, mean * 100, ninetieth * 100,
                ))
            }
        }
        try write(report)
    }

    /// Has to run alone with `--filter measuresTheMemoryUse`, because memory that other tests released is used again and
    /// makes the results far too low.
    @Test("Measures the memory use of a layout")
    func measuresTheMemoryUseOfALayout() throws {
        var report: [String] = []
        // For the same reason, nothing is released before the end.
        var layouts: [DocumentLayout] = []
        for (name, source) in [
            ("short paragraphs", (0 ..< 10000).map { "Item \($0)" }.joined(separator: "\n\n")),
            (
                "long paragraphs",
                (0 ..< 1000).map { "\($0) " + String(repeating: "word and ", count: 200) }.joined(separator: "\n\n"),
            ),
            ("code", "```\n" + (0 ..< 20000).map { "let value\($0) = compute(\($0))" }.joined(separator: "\n") + "\n```"),
        ] {
            let request = LayoutRequest(source)
            let engine = LayoutEngine(cache: LayoutCache(costLimit: .max))
            let before = Self.memoryFootprint
            let layout = engine.finishedLayout(request)
            let used = Self.memoryFootprint - before
            layouts.append(layout)
            report.append("""
            \(name): \(layout.units.count) units, \(source.utf16.count) characters, \(used / layout.units.count) bytes per unit, \
            total \(used), estimated \(engine.cache.statistics.cost)
            """)
        }
        #expect(layouts.allSatisfy { $0.isComplete })
        try write(report)
    }

    func measure(_ name: String, repetitions: Int, _ body: () -> Void) -> String {
        let clock = ContinuousClock()
        let durations = (0 ..< repetitions).map { _ in clock.measure(body) }.sorted()
        return "\(name): median \(format(durations[repetitions / 2])), slowest \(format(durations[repetitions - 1]))"
    }

    private func format(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.milliseconds], fractionalPart: .show(length: 3)))
    }

    func write(_ report: [String]) throws {
        try FileHandle.standardError.write(contentsOf: Data((report.joined(separator: "\n") + "\n").utf8))
    }
}
#endif
