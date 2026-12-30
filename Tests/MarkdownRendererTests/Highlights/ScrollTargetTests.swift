#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@MainActor
struct ScrollTargetTests {
    /// A conversation in which most of the messages do not exist yet.
    @Observable
    final class Model {
        struct Target: Equatable {
            let message: Int
            var range: NSRange
        }

        // MARK: - Public Properties
        let sources: [String]
        let documents: [MarkdownDocument]
        /// What has to become visible.
        var target: Target?
        /// The same, as soon as its row exists.
        var scrollTarget: Target?
        @ObservationIgnored var rows: Set<Int> = []

        // MARK: - Private Properties
        #if os(tvOS)
        /// The lazy stack of tvOS puts rows on top of each other if some are more than a hundred screens high. When the hidden
        /// one gets its real height, the text on screen moves.
        private static let longMessageLength = 40
        #else
        /// So long that a view with a string parses it in the background.
        private static let longMessageLength = 400
        #endif

        // MARK: - Initializers
        init(count: Int) {
            sources = (0 ..< count).map { index in
                let paragraphs = (0 ..< (index % 5 == 0 ? Self.longMessageLength : 5 + index * 7 % 40)).map {
                    "Paragraph \($0) of message \(index). " + String(repeating: "word ", count: 30)
                }
                return paragraphs.joined(separator: "\n\n") + "\n\nThe needle of message \(index)."
            }
            documents = sources.map { MarkdownDocument(parsing: $0) }
        }

        // MARK: - Methods
        func find(in message: Int) {
            let range = (documents[message].text as NSString).range(of: "needle")
            target = Target(message: message, range: range)
        }
    }

    private struct Conversation: View {
        // MARK: - Public Properties
        let model: Model
        let parsesInBackground: Bool

        // MARK: - Subviews
        var body: some View {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        ForEach(model.documents.indices, id: \.self) { index in
                            Group {
                                if parsesInBackground {
                                    MarkdownView(model.sources[index])
                                } else {
                                    MarkdownView(model.documents[index])
                                }
                            }
                            .markdownScrollTarget(target(for: index))
                            .onAppear { model.rows.insert(index) }
                            .onDisappear { model.rows.remove(index) }
                        }
                    }
                }
                .task(id: model.target) { await scrollToTarget(proxy) }
            }
        }

        // MARK: - Methods
        private func scrollToTarget(_ proxy: ScrollViewProxy) async {
            guard let target = model.target else { return }
            var attempts = 0
            while !model.rows.contains(target.message), !Task.isCancelled {
                // With such different heights, SwiftUI sometimes misses a row, whatever is in it. Then it helps to come from
                // somewhere else. With an anchor, it would keep returning to the edge of the row.
                if attempts > 1 {
                    proxy.scrollTo(attempts.isMultiple(of: 2) ? 0 : model.documents.count - 1)
                    try? await Task.sleep(for: .milliseconds(20))
                }
                proxy.scrollTo(target.message)
                try? await Task.sleep(for: .milliseconds(50))
                attempts += 1
            }
            if !Task.isCancelled { model.scrollTarget = target }
        }

        private func target(for index: Int) -> Binding<NSRange?> {
            Binding {
                model.scrollTarget.flatMap { $0.message == index ? $0.range : nil }
            } set: { range in
                if range == nil { (model.target, model.scrollTarget) = (nil, nil) }
            }
        }
    }

    private struct Single: View {
        // MARK: - State Properties
        @Binding var target: NSRange?

        // MARK: - Public Properties
        let source: String

        // MARK: - Subviews
        var body: some View {
            ScrollView {
                MarkdownView(source, isComplete: false).markdownScrollTarget($target)
            }
        }
    }

    /// The state of an app, which is not a part of a view.
    private final class Box {
        var target: NSRange?
    }

    /// The position of the text in the window, or `nil` if its message does not exist.
    private func frame(ofNeedleIn message: Int, model: Model, host: HostedView<Conversation>) -> CGRect? {
        let range = (model.documents[message].text as NSString).range(of: "needle")
        guard let view = host.textViews.first(where: { $0.document.text == model.documents[message].text }),
              let rect = view.controller.layout.textRects(for: range).first else { return nil }
        return rect.offsetBy(dx: host.frame(of: view).minX, dy: host.frame(of: view).minY)
    }

    @Test("Scrolls to a text in a row that did not exist before, and stays there", arguments: [false, true])
    func scrollsToARowThatDidNotExist(parsesInBackground: Bool) async throws {
        let model = Model(count: 300)
        let host = HostedView(Conversation(model: model, parsesInBackground: parsesInBackground))
        let screen = CGRect(x: 0, y: 0, width: 400, height: 600)
        for message in [150, 151, 7, 299, 0, 298] {
            model.find(in: message)
            await host.wait { model.target == nil }
            #expect(model.target == nil)
            // On a slow machine, the rows around it can still be getting their real heights.
            await host.wait { frame(ofNeedleIn: message, model: model, host: host).map(screen.contains) == true }
            // SwiftUI also scrolls, and must not have the last word.
            for _ in 0 ..< 20 {
                try await Task.sleep(for: .milliseconds(10))
                host.layOut()
            }
            let frame = try #require(frame(ofNeedleIn: message, model: model, host: host), "Message \(message)")
            #expect(screen.contains(frame), "Message \(message)")
        }
    }

    // MARK: One view
    @Test("Keeps a target until its text arrives, and forgets one that was removed")
    func waitsForTheText() async throws {
        let paragraphs = String(repeating: "Some words in a paragraph.\n\n", count: 100)
        let box = Box()
        let binding = Binding { box.target } set: { box.target = $0 }
        box.target = (MarkdownDocument(parsing: paragraphs + "needle").text as NSString).range(of: "needle")
        let host = HostedView(Single(target: binding, source: "Some words"))
        let view = try #require(host.textView)
        for _ in 0 ..< 5 {
            try await Task.sleep(for: .milliseconds(10))
            host.layOut()
        }
        #expect(box.target != nil && view.scrollRequest == nil && host.frame(of: view).minY >= 0)
        host.content = Single(target: binding, source: paragraphs + "needle")
        await host.wait { box.target == nil }
        #expect(box.target == nil && host.frame(of: view).minY < -1000)

        let position = host.frame(of: view).minY
        box.target = NSRange(location: 0, length: 1)
        host.content = Single(target: binding, source: paragraphs + "needle ")
        box.target = nil
        host.content = Single(target: binding, source: paragraphs + "needle  ")
        #expect(view.scrollRequest == nil || host.frame(of: view).minY == position)
    }
}
#endif
