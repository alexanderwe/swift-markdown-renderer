// The views for watchOS are only part of other platforms in debug builds.
#if os(watchOS) || DEBUG
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Views of the app on watchOS.
@MainActor
struct StackedCustomBlockTests {
    private func height(_ view: some View) throws -> CGFloat {
        let renderer = ImageRenderer(content: view.font(.system(size: 17)))
        renderer.proposedSize = ProposedViewSize(width: 200, height: nil)
        return try #require(renderer.cgImage).height.cgFloat
    }

    @Test("A long block is a single row with the view of the app")
    func aLongBlockIsASingleRow() throws {
        let code = (0 ..< 500).map { "line \($0)" }.joined(separator: "\n")
        let document = MarkdownDocument(parsing: "```a\n\(code)\n```")
        #expect(document.segments.count > 1)
        var received: [MarkdownCustomBlock<MarkdownCodeBlock>] = []
        let view = StackedDocument(document: document).markdownBlockView(for: .codeBlock(language: "a")) { block in
            received.append(block)
            return Color.red.frame(width: 50, height: 70)
        }
        #expect(try height(view) == 70)
        #expect(received.first?.content.code == code && received.first?.isComplete == true)
    }

    @Test("HTML can have a view, and is text without one")
    func showsHTML() throws {
        let document = StackedDocument(document: MarkdownDocument(parsing: "<video></video>"))
        #expect(try height(document) < 70)
        #expect(try height(document.markdownBlockView(for: .html(element: "video")) { _ in Color.red.frame(height: 70) }) == 70)
        #expect(try height(document.markdownBlockView(for: .html) { _ in Color.red.frame(height: 70) }) == 70)
    }

    @Test("Other blocks and nested Markdown stay as they are")
    func otherBlocksStayAsTheyAre() throws {
        let document = StackedDocument(document: MarkdownDocument(parsing: "```a\n1\n```\n\nText"))
        let usual = try height(document)
        #expect(try height(document.markdownBlockView(for: .table) { _ in Color.red }) == usual)
        let nested = document
            .markdownBlockView(for: .codeBlock) { StackedDocument(document: MarkdownDocument(parsing: $0.source)) }
        #expect(try height(nested) == usual)
    }

    @Test("Links in the view of the app open without a permission, which is only about the text")
    func linksInTheViewOfTheAppOpen() throws {
        struct LinkView: View {
            @Environment(\.openURL) private var openURL
            let receive: (OpenURLAction) -> Void

            var body: some View {
                receive(openURL)
                return Color.red.frame(height: 70)
            }
        }
        var (opened, action): ([URL], OpenURLAction?) = ([], nil)
        let view = StackedDocument(document: MarkdownDocument(parsing: "```a\n1\n```"))
            .markdownBlockView(for: .codeBlock) { _ in LinkView { action = $0 } }
            .environment(\.openURL, OpenURLAction { url in
                opened.append(url)
                return .handled
            })
        #expect(try height(view) == 70)
        let url = try #require(URL(string: "https://example.com"))
        let receivedAction = try #require(action)
        receivedAction(url)
        #expect(opened == [url])
    }
}

extension Int {
    fileprivate var cgFloat: CGFloat { CGFloat(self) }
}
#endif
