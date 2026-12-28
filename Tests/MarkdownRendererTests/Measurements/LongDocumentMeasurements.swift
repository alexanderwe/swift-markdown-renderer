#if os(macOS)
import CoreGraphics
import Foundation
import MarkdownCore
import Testing
@testable import MarkdownRenderer

/// Measures the main thread while somebody scrolls through a single long document. Only release builds give meaningful numbers.
///
/// ```sh
/// MARKDOWN_MEASURE=1 swift test -c release --traits Math -Xswiftc -enable-testing -Xswiftc -DDEBUG --filter
/// LongDocumentMeasurements
/// ```
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MARKDOWN_MEASURE"] != nil))
@MainActor
struct LongDocumentMeasurements {
    @Test("Measures a list of 5,000 items", arguments: [false, true])
    func measuresList(hasFormulas: Bool) async {
        let items = (0 ..< 5000).map { index in
            // Every formula is another one, so that none of them is known already.
            let formula = hasFormulas && index.isMultiple(of: 8) ? "With $n = \(index)$, one" : "The"
            return "- **Item \(index)** \(formula) calm river follows a narrow bridge, and the old lantern stays bright."
        }
        let document = await MarkdownDocument.parse(items.joined(separator: "\n"))
        for _ in 0 ..< 3 {
            let controller = makeController(document)
            var area = CGRect(x: 0, y: 0, width: 400, height: 800)
            controller.showArea(area)
            let first = await mainThreadTime { controller.updateLayout(width: 400) }
            // The rest of the document is ready before most people begin to scroll.
            let rest = await mainThreadTime { try? await Task.sleep(for: .milliseconds(1000)) }
            var steps: [Double] = []
            for _ in 0 ..< 200 {
                await steps.append(mainThreadTime {
                    area.origin.y += 66
                    controller.showArea(area)
                    try? await Task.sleep(for: .milliseconds(8))
                })
            }
            let jump = await mainThreadTime {
                area.origin.y = controller.layout.size.height / 2
                controller.showArea(area)
                try? await Task.sleep(for: .milliseconds(300))
            }
            steps.sort()
            report("""
            \(hasFormulas ? "with" : "without") formulas: first \(format(first)), completing \(format(rest)), \
            step median \(format(steps[100])), 95 % \(format(steps[190])), longest \(format(steps[199])), jump \(format(jump))
            """)
        }
    }

    @Test("Measures the first screen of a megabyte of text")
    func measuresLargeDocument() async {
        let paragraph = "The calm river follows a narrow bridge, and the old lantern stays bright. "
        let source = (0 ..< 4000).map { index in
            "Paragraph \(index)\(index.isMultiple(of: 8) ? " with $n = \(index)$" : ""): " + String(
                repeating: paragraph,
                count: 3,
            )
        }.joined(separator: "\n\n")
        let document = await MarkdownDocument.parse(source)
        for _ in 0 ..< 3 {
            let controller = makeController(document)
            controller.showArea(CGRect(x: 0, y: 0, width: 400, height: 800))
            let first = await mainThreadTime { controller.updateLayout(width: 400) }
            let rest = await mainThreadTime { try? await Task.sleep(for: .milliseconds(1000)) }
            report("\(source.utf8.count) bytes: first \(format(first)), completing \(format(rest))")
        }
    }

    /// A controller without anything in its caches.
    private func makeController(_ document: MarkdownDocument) -> DocumentController {
        let controller = DocumentController(document: document, engine: .isolated(), attachmentStore: AttachmentStore())
        // A view does the same.
        controller.didLoadAttachments = { [weak controller] _ in
            if let controller, controller.needsLayout { controller.updateLayout(width: 400) }
        }
        return controller
    }

    /// The milliseconds the main thread was busy, which also includes everything that arrives during the action.
    private func mainThreadTime(_ action: () async -> Void) async -> Double {
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        await action()
        return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1_000_000
    }

    private func format(_ milliseconds: Double) -> String {
        milliseconds.formatted(.number.precision(.fractionLength(2))) + " ms"
    }

    private func report(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }
}
#endif
