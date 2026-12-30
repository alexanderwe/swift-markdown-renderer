import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// The main thread is shared with all other tests, which need most of the time.
@Suite(.timeLimit(.minutes(5)))
@MainActor
struct MarkdownStreamTests {
    @Test("Pieces of any size lead to the same document as the whole text", arguments: [1, 3, 50, 100_000])
    func piecesOfAnySizeLeadToTheSameDocument(length: Int) async {
        let source = TestDocuments.everything
        let stream = MarkdownStream()
        var rest = Substring(source)
        while !rest.isEmpty {
            stream.append(String(rest.prefix(length)))
            rest = rest.dropFirst(length)
            // Pieces also arrive while the previous ones are parsed.
            await Task.yield()
        }
        stream.finish()
        #expect(!stream.isFinished)
        await stream.waitForUpdates()
        #expect(stream.isFinished)
        #expect(stream.document == MarkdownDocument(parsing: source))
    }

    @Test("Closes open markup until the end is known")
    func closesOpenMarkupUntilTheEndIsKnown() async {
        let stream = MarkdownStream("Some **bo")
        #expect(stream.document.text == "Some bo")
        stream.append("ld")
        await stream.waitForUpdates()
        #expect(stream.document.text == "Some bold")
        stream.finish()
        await stream.waitForUpdates()
        #expect(stream.document.text == "Some **bold")
        stream.append(" ignored")
        stream.finish()
        await stream.waitForUpdates()
        #expect(stream.document.text == "Some **bold")
    }

    @Test("Combines pieces that arrive in quick succession")
    func combinesPiecesThatArriveInQuickSuccession() async throws {
        let stream = MarkdownStream()
        let changes = Task {
            var count = 0
            for await document in Observations({ stream.document }) {
                count += 1
                if document.text.count == 300 { break }
            }
            return count
        }
        for _ in 0 ..< 300 {
            stream.append("a")
            try await Task.sleep(for: .microseconds(100))
        }
        let count = await changes.value
        #expect(count > 1 && count < 60)
    }

    #if !os(watchOS)
    @Test("A view shows new text with an animation, but not the text that was there before")
    func aViewShowsNewTextWithAnAnimation() async throws {
        func content(_ stream: MarkdownStream) -> some View {
            MarkdownView(stream).markdownStreamingAnimation(.fade(duration: 60))
        }
        let stream = MarkdownStream("Hello")
        let host = HostedView(content(stream))
        #expect(try #require(host.textView).controller.animatedUnits().isEmpty)
        stream.append(" world")
        await stream.waitForUpdates()
        while host.textView?.document.text != "Hello world" {
            try await Task.sleep(for: .milliseconds(1))
            host.layOut()
        }
        #expect(try #require(host.textView).controller.animatedUnits() == [0])

        host.content = content(MarkdownStream("Another answer"))
        #expect(host.textView?.document.text == "Another answer")
        #expect(try #require(host.textView).controller.animatedUnits().isEmpty)
    }
    #endif
}
