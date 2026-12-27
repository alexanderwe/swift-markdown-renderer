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
        }
    }
}

struct WatchContentView: View {
    @State private var path = LaunchArguments.page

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
                WatchPage(title: page.title, source: page.source, notice: page.plannedFeatures.notice)
            }
            .navigationDestination(for: TestDocument.self) { document in
                WatchPage(title: document.title, source: document.source, notice: nil)
            }
        }
    }
}

private struct WatchPage: View {
    let title: String
    let source: String
    let notice: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let notice {
                    Label(notice, systemImage: "hammer")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                MarkdownView(source)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .scenePadding(.horizontal)
        }
        .navigationTitle(title)
    }
}

private struct WatchChatScreen: View {
    private let messages = Array(ChatMessage.samples().prefix(6))

    @State private var reply: StreamingReply?

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(messages) { MessageRow($0) }
                if let reply {
                    MessageRow(role: .assistant) { MarkdownView(reply.source, isComplete: reply.isFinished) }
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
