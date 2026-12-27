import SwiftUI

/// A conversation with a simulated answer that arrives piece by piece.
struct ChatScreen: View {
    private enum History: Int, CaseIterable {
        case short = 0
        case long = 10000

        var title: String {
            switch self {
            case .short: "Short"
            case .long: "10,000 messages"
            }
        }
    }

    @State private var history = History.short
    @State private var messages: [ChatMessage] = []
    @State private var reply: StreamingReply?
    @State private var tokensPerSecond = 60.0

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 20) {
                ForEach(messages) { message in
                    MessageRow(message)
                        #if os(tvOS)
                        .focusable() // Scrolling on tvOS works by moving the focus.
                        #endif
                }
                if let reply {
                    StreamingRow(reply: reply)
                }
            }
            .padding()
            .readableWidth()
        }
        .defaultScrollAnchor(.bottom)
        .overlay {
            if messages.isEmpty {
                ProgressView("Preparing messages…")
            }
        }
        .rendererNotice()
        .navigationTitle("Chat")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbar }
        .task(id: history) {
            messages = []
            reply = nil
            messages = history == .short
                ? ChatMessage.samples()
                : await ChatMessage.generatedHistory(count: history.rawValue)
        }
        .task(id: reply.map(ObjectIdentifier.init)) {
            // The task is cancelled if the answer is stopped or the screen disappears.
            try? await reply?.stream { tokensPerSecond }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if let reply, !reply.isFinished {
                Button("Stop", systemImage: "stop.fill") { self.reply = nil }
            } else {
                Button("Stream Reply", systemImage: "play.fill") {
                    reply = StreamingReply(answer: TestDocument.longAnswer.source)
                }
                .disabled(messages.isEmpty)
            }
        }
        ToolbarItem(placement: .automatic) {
            Menu("Options", systemImage: "slider.horizontal.3") {
                Picker("Speed", selection: $tokensPerSecond) {
                    ForEach([15.0, 60, 200, 1000], id: \.self) { rate in
                        Text("\(Int(rate)) tokens per second").tag(rate)
                    }
                }
                Picker("History", selection: $history) {
                    ForEach(History.allCases, id: \.self) { Text($0.title) }
                }
            }
        }
    }
}

/// The only view that reads the text of the answer, so nothing else is updated while it arrives.
private struct StreamingRow: View {
    let reply: StreamingReply

    var body: some View {
        MessageRow(role: .assistant) { MarkdownPreview(reply.source) }
            .accessibilityIdentifier("streaming-reply")
    }
}

#Preview {
    NavigationStack { ChatScreen() }
}
