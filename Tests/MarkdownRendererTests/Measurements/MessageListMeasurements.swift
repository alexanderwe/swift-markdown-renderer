#if os(macOS)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Measures how long the main thread needs to scroll through a chat. Only release builds give meaningful numbers.
///
/// ```sh
/// MARKDOWN_MEASURE=1 swift test -c release -Xswiftc -enable-testing -Xswiftc -DDEBUG --filter MessageListMeasurements
/// ```
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["MARKDOWN_MEASURE"] != nil))
@MainActor
struct MessageListMeasurements {
    private struct MessageList: View {
        // MARK: - Public Properties
        let messages: [MarkdownDocument]

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(messages.indices, id: \.self) { MarkdownView(messages[$0]) }
                }
            }
        }
    }

    @Test("Measures scrolling through 2,000 messages without custom views")
    func measuresScrollingThroughMessages() throws {
        try measure { $0 }
    }

    @Test("Measures the same messages if there are views for blocks that none of them contains")
    func measuresScrollingWithUnusedViews() throws {
        try measure { list in
            list.markdownBlockView(for: .codeBlock(language: "a")) { _ in Color.red }
                .markdownBlockView(for: .table) { _ in Color.red }
        }
    }

    private func measure(_ modify: (MessageList) -> some View) throws {
        // Every message has a text of its own, so that the cache does not make later ones faster.
        let messages = (0 ..< 2000).map { index in
            MarkdownDocument(
                parsing: "Message \(index)\n\n" + TestDocuments.long(paragraphs: 6 + index % 5)
                    .replacing("value", with: "value\(index)"),
            )
        }
        var medians: [Duration] = []
        for _ in 0 ..< 5 {
            LayoutCache.shared.removeAll()
            let host = HostedView(modify(MessageList(messages: messages)), size: CGSize(width: 500, height: 800))
            let scrollView = try #require(host.textView?.enclosingScrollView)
            let steps = (0 ..< 400).map { _ in
                ContinuousClock().measure {
                    let y = scrollView.contentView.bounds.minY + 150
                    scrollView.contentView.scroll(to: CGPoint(x: 0, y: y))
                    scrollView.reflectScrolledClipView(scrollView.contentView)
                    host.layOut()
                    host.textViews.forEach { $0.displayIfNeeded() }
                }
            }.sorted()
            medians.append(steps[steps.count / 2])
            report(
                "scrolling by 150 points: median \(format(steps[200])), 95 % \(format(steps[380])), "
                    + "sum \(format(steps.reduce(.zero, +)))",
            )
        }
        report("best median \(format(medians.min() ?? .zero))")
    }

    private func format(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.milliseconds], fractionalPart: .show(length: 3)))
    }

    private func report(_ line: String) {
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }
}
#endif
