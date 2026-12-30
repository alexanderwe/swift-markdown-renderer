#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

extension LayoutMeasurements {
    @Test("Measures long tables")
    @MainActor
    func measuresLongTables() async throws {
        var report: [String] = []
        let source = TestTables.generated(rows: 1000)
        let request = LayoutRequest(source)
        let warm = LayoutEngine.isolated()
        // The fonts are the same for every table of an app.
        _ = warm.finishedLayout(LayoutRequest(TestTables.small))
        report.append(measure("1000 × 5 table, parsing", repetitions: 20) { _ = MarkdownDocument(parsing: source) })
        report.append(measure("1000 × 5 table, first screen with an empty cache", repetitions: 20) {
            firstScreen(of: request, engine: .isolated())
        })
        let style = LayoutCache.shared.resolvedStyle(for: request.style)
        report.append(measure("1000 × 5 table, finding the column widths", repetitions: 20) {
            _ = DocumentArranger(document: request.document, width: 360, style: style, attachmentSizes: [:], cache: LayoutCache())
        })

        let engine = LayoutEngine.isolated()
        let clock = ContinuousClock()
        let start = clock.now
        let complete = try await engine.completeLayout(request)
        report.append("1000 × 5 table, complete in background: \(clock.now - start), \(engine.cache.statistics)")
        for (name, row) in [("one more row", "| new | row | with | five | cells |"), (
            "one more row that widens a column",
            "| a new row | with a cell that is wider than all other cells | a | b | c |",
        )] {
            let documents = (0 ..< 20).map { MarkdownDocument(parsing: source + "\n" + row + String(repeating: " ", count: $0)) }
            var next = 0
            report.append(measure("1000 × 5 table, \(name)", repetitions: 20) {
                // A budget like in the view. The cache still knows the longer version from the previous repetition.
                engine.cache.removeAll()
                let update = LayoutRequest(document: documents[next], width: 360, style: request.style, visibleRect: CGRect(
                    x: 0, y: complete.size.height - 800, width: 360, height: 800,
                ))
                next += 1
                _ = engine.layout(update, reusing: complete, budget: .milliseconds(4))
            })
        }

        var colors = RenderStyle(table: InvoiceTableStyle())
        let colored = engine.finishedLayout(LayoutRequest(source, style: colors))
        colors.tableStyle = InvoiceTableStyle(accent: .purple)
        report.append(measure("1000 × 5 table, other colors", repetitions: 5) {
            _ = engine.finishedLayout(LayoutRequest(source, style: colors), reusing: colored)
        })
        let all = NSRange(location: 0, length: request.document.text.utf16.count)
        report.append(measure("1000 × 5 table, highlight of everything", repetitions: 20) {
            _ = complete.selectionRects(for: all)
        })
        report.append(measure("20 columns, wrapping", repetitions: 20) {
            _ = LayoutEngine.isolated().finishedLayout(LayoutRequest(
                TestTables.generated(rows: 20, columns: 20),
                style: RenderStyle(table: .automatic, layout: .wraps),
            ))
        })
        try write(report)
    }

    private func firstScreen(of request: LayoutRequest, engine: LayoutEngine) {
        var layout = DocumentLayout.empty
        repeat {
            layout = engine.layout(request, reusing: layout, budget: .milliseconds(4))
        } while layout.units[layout.unitIndices(in: request.visibleRect)].contains { $0.content == nil }
    }
}
#endif
