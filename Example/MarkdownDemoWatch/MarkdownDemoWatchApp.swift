import MarkdownRenderer
import SwiftUI

/// Shows the same documents as the main app on the small screen, and an answer that arrives piece by piece.
@main
struct MarkdownDemoWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchContentView()
                // Links have the tint of the app, which is gray on watchOS if nothing else is set.
                .tint(.blue)
                // All texts belong to the app, so their links can lead anywhere.
                .markdownAllowsOpeningLinks()
        }
    }
}

struct WatchContentView: View {
    // MARK: - State Properties
    @State private var path = LaunchArguments.page

    // MARK: - Subviews
    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section("Chat") {
                    NavigationLink("Streaming Reply") { WatchChatScreen() }
                }
                Section("Gallery") {
                    ForEach(GalleryPage.allCases) { page in
                        NavigationLink(value: page) {
                            Label(page.title, systemImage: page.systemImage)
                        }
                    }
                }
                Section("Test Documents") {
                    ForEach(TestDocument.allCases) { document in
                        NavigationLink(document.title, value: document)
                    }
                }
            }
            .navigationTitle("Markdown")
            .navigationDestination(for: GalleryPage.self) { page in
                WatchPage(title: page.title, source: page.source)
            }
            .navigationDestination(for: TestDocument.self) { document in
                WatchPage(title: document.title, source: document.source)
            }
        }
    }
}

private struct WatchPage: View {
    // MARK: - Public Properties
    let title: String
    let source: String

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            MarkdownView(source)
                // These texts belong to the app, so their images can come from any server.
                .markdownImageLoader(.remote)
                .frame(maxWidth: .infinity, alignment: .leading)
                .scenePadding(.horizontal)
        }
        .navigationTitle(title)
    }
}

private struct WatchChatScreen: View {
    // MARK: - State Properties
    @State private var reply: StreamingReply?

    // MARK: - Private Properties
    private let messages = Array(ChatMessage.samples().prefix(6))

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(messages) { MessageRow($0) }
                if let reply {
                    MessageRow(role: .assistant) { MarkdownView(reply.text) }
                } else {
                    Button("Stream Reply") {
                        reply = StreamingReply(answer: TestDocument.chatReplies.joined(separator: "\n\n"))
                    }
                }
            }
            .scenePadding(.horizontal)
        }
        .defaultScrollAnchor(.bottom)
        .navigationTitle("Chat")
        .task(id: reply.map(ObjectIdentifier.init)) {
            await reply?.stream { 30 }
        }
    }
}

#Preview {
    WatchContentView()
}
