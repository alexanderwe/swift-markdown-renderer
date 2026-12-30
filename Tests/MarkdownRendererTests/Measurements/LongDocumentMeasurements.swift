#if os(macOS)
import CoreGraphics
import Foundation
import MarkdownRendererCore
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

    @Test("Measures the first screen of documents with different contents", arguments: [20000, 1_000_000], [
        "text", "formulas", "tables",
    ])
    func measuresFirstScreen(bytes: Int, content: String) async {
        let paragraph = "The calm river follows a narrow bridge, and the old lantern stays bright. "
        var source = ""
        var index = 0
        while source.utf8.count < bytes {
            index += 1
            source += "Paragraph \(index)\(content == "formulas" ? " with $n = \(index)$" : ""): "
                + String(repeating: paragraph, count: 3) + "\n\n"
            if content == "tables", index.isMultiple(of: 6) {
                source += "| Name | Value |\n|---|--:|\n"
                    + (0 ..< 5).map { "| Row \($0) of \(index) | \(index * $0) |\n" }.joined() + "\n"
            }
        }
        let document = await MarkdownDocument.parse(source)
        var firsts: [Double] = []
        var rests: [Double] = []
        for _ in 0 ..< 7 {
            let controller = makeController(document)
            controller.showArea(CGRect(x: 0, y: 0, width: 400, height: 800))
            await firsts.append(mainThreadTime {
                // SwiftUI measures the view before it lays it out.
                _ = controller.size(fitting: 400)
                controller.updateLayout(width: 400)
            })
            await rests.append(mainThreadTime { try? await Task.sleep(for: .milliseconds(500)) })
        }
        report("\(bytes) bytes with \(content): first \(format(firsts.sorted()[3])), completing \(format(rests.sorted()[3]))")
    }

    @Test("Measures a single large table", arguments: [10, 50, 200])
    func measuresLargeTable(size: Int) async {
        let rows = (0 ... size).map { row in
            "|" + (0 ..< size).map { column in
                switch column % 3 {
                case 0: "**row \(row)**|"
                case 1: "\(row * column)|"
                default: "`value` \(row + column)|"
                }
            }.joined()
        }
        let delimiter = "|" + String(repeating: "---|", count: size)
        let source = ([rows[0], delimiter] + rows.dropFirst()).joined(separator: "\n")
        let document = await MarkdownDocument.parse(source)
        var firsts: [Double] = []
        var rests: [Double] = []
        for _ in 0 ..< 7 {
            let controller = makeController(document)
            controller.showArea(CGRect(x: 0, y: 0, width: 400, height: 800))
            await firsts.append(mainThreadTime {
                _ = controller.size(fitting: 400)
                controller.updateLayout(width: 400)
            })
            await rests.append(mainThreadTime { try? await Task.sleep(for: .milliseconds(700)) })
        }
        report("table \(size) × \(size): first \(format(firsts.sorted()[3])), completing \(format(rests.sorted()[3]))")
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
