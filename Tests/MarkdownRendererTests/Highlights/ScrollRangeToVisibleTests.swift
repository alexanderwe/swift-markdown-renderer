#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct ScrollRangeToVisibleTests {
    /// Text in the scroll view of an app that knows nothing about the library.
    private struct Content: View {
        // MARK: - Public Properties
        let document: MarkdownDocument
        let barHeight: CGFloat

        // MARK: - Initializers
        init(source: String, barHeight: CGFloat = 0) {
            // A view with a string parses a long one in the background.
            document = MarkdownDocument(parsing: source)
            self.barHeight = barHeight
        }

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                VStack(spacing: 0) {
                    Color.green.frame(height: 300)
                    MarkdownView(document).font(.system(size: 17))
                    Color.green.frame(height: 300)
                }
            }
            .safeAreaInset(edge: .top, spacing: 0) { Color.red.opacity(0.5).frame(height: barHeight) }
            .safeAreaInset(edge: .bottom, spacing: 0) { Color.red.opacity(0.5).frame(height: barHeight) }
        }
    }

    // MARK: - Private Properties
    private static let size = CGSize(width: 400, height: 600)

    private let visibleArea = CGRect(origin: .zero, size: size)

    // MARK: - Methods
    private func frame(of range: NSRange, in host: HostedView<Content>) throws -> CGRect {
        let view = try #require(host.textView)
        let rect = try #require(view.controller.layout.textRects(for: range).first)
        return rect.offsetBy(dx: host.frame(of: view).minX, dy: host.frame(of: view).minY)
    }

    @Test("Finds the real position in a long document whose heights are estimated")
    func scrollsInALongDocument() async throws {
        let source = (0 ..< 6).map { "\(TestDocuments.long(paragraphs: 400))\n\nThe needle\($0) is here." }
            .joined(separator: "\n\n")
        let host = HostedView(Content(source: source), size: Self.size)
        let view = try #require(host.textView)
        for index in [5, 0, 3, 2, 4, 1] {
            let range = (view.document.text as NSString).range(of: "needle\(index)")
            view.scrollRangeToVisible(range)
            host.layOut()
            #expect(try visibleArea.contains(frame(of: range, in: host)), "Needle \(index)")
            // Nothing moves afterwards, although the rest of the document is still laid out.
            for _ in 0 ..< 10 {
                try await Task.sleep(for: .milliseconds(10))
                host.layOut()
            }
            #expect(try visibleArea.contains(frame(of: range, in: host)), "Needle \(index)")
        }
        await host.wait { view.scrollRequest == nil }
        #expect(view.scrollRequest == nil)
    }

    @Test("The text does not end behind a bar at the edge, such as one for finding text")
    func staysClearOfBars() async throws {
        let source = (0 ..< 200).map { "Paragraph \($0)." }.joined(separator: "\n\n")
        let host = HostedView(Content(source: source, barHeight: 100), size: Self.size)
        let view = try #require(host.textView)
        for number in [150, 20, 199, 0] {
            let range = (view.document.text as NSString).range(of: "Paragraph \(number).")
            view.scrollRangeToVisible(range)
            // The scroll view of SwiftUI does not know the height of new text at once.
            await host.wait { view.scrollRequest == nil }
            let frame = try frame(of: range, in: host)
            #expect(frame.minY >= 100 && frame.maxY <= 500, "Paragraph \(number): \(frame)")
        }
    }

    @Test("Does not move if the text is visible already")
    func staysIfTheTextIsVisible() throws {
        let host = HostedView(Content(source: TestDocuments.long(paragraphs: 100)), size: Self.size)
        let view = try #require(host.textView)
        let position = host.frame(of: view).minY
        view.scrollRangeToVisible(NSRange(location: 0, length: 5))
        host.layOut()
        #expect(host.frame(of: view).minY == position)
    }

    @Test("Shows the beginning of a range that is higher than the visible area")
    func showsTheBeginningOfALongRange() throws {
        let words = String(repeating: "word ", count: 3000)
        let host = HostedView(Content(source: "\(TestDocuments.long(paragraphs: 50))\n\nBeginning \(words)"), size: Self.size)
        let view = try #require(host.textView)
        let text = view.document.text as NSString
        let start = text.range(of: "Beginning")
        view.scrollRangeToVisible(NSRange(location: start.location, length: text.length - start.location))
        host.layOut()
        #expect(try visibleArea.contains(frame(of: start, in: host)))
    }

    @Test("Shows text at the edge of wide code and wide tables", arguments: [
        "```\n\(String(repeating: "wide ", count: 60))needle\n```",
        "|\(String(repeating: " Column |", count: 30)) needle |\n|\(String(repeating: "---|", count: 31))\n",
    ])
    func scrollsWideContent(block: String) throws {
        let host = HostedView(Content(source: "\(TestDocuments.long(paragraphs: 80))\n\n\(block)"), size: Self.size)
        let view = try #require(host.textView)
        let range = (view.document.text as NSString).range(of: "needle")
        view.scrollRangeToVisible(range)
        host.layOut()
        #expect(try visibleArea.contains(frame(of: range, in: host)))
    }

    @Test("Waits for the first layout, and only the last request counts")
    func waitsForTheFirstLayout() async throws {
        let source = "\(TestDocuments.long(paragraphs: 200))\n\nThe needle."
        let host = HostedView(Content(source: ""), size: Self.size)
        let view = try #require(host.textView)
        host.content = Content(source: source)
        view.updateStyle { $0 = RenderStyle(font: .system(size: 18)) }
        #expect(view.controller.needsLayout)
        let range = (view.document.text as NSString).range(of: "needle")
        var calls: [String] = []
        view.scrollToRange(NSRange(location: 0, length: 1)) { calls.append("first") }
        view.scrollToRange(range) { calls.append("second") }
        #expect(calls.isEmpty)
        await host.wait { !calls.isEmpty }
        #expect(calls == ["second"])
        #expect(try visibleArea.contains(frame(of: range, in: host)))
    }

    @Test("Ranges that do not exist are ignored")
    func ignoresRangesThatDoNotExist() throws {
        let host = HostedView(Content(source: "Text"), size: Self.size)
        let view = try #require(host.textView)
        for range in [
            NSRange(location: NSNotFound, length: 0),
            NSRange(location: 500, length: 10),
            NSRange(location: -3, length: 1),
        ] {
            view.scrollRangeToVisible(range)
            host.layOut()
        }
        #expect(view.scrollRequest == nil)
        HostedView(Content(source: ""), size: Self.size).textView?.scrollRangeToVisible(NSRange(location: 0, length: 0))
    }
}
#endif
