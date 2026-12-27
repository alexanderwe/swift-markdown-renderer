import SwiftUI

/// Shows the same documents as the main app on the small screen, and an answer that arrives piece by piece.
@main
struct MarkdownDemoWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchContentView()
        }
    }
}

struct WatchContentView: View {
    var body: some View {
        NavigationStack {
            List {
                if PreviewRenderer.kind == .placeholder {
                    Label("Placeholder: this is plain text. The renderer is not connected yet.", systemImage: "hammer")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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
            }
            .navigationTitle("Markdown")
            .navigationDestination(for: GalleryPage.self) { page in
                ScrollView { MarkdownPreview(page.source).scenePadding(.horizontal) }
                    .navigationTitle(page.title)
            }
        }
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
                    MessageRow(role: .assistant) { MarkdownPreview(reply.source) }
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
            try? await reply?.stream { 30 }
        }
    }
}

#Preview {
    WatchContentView()
}
