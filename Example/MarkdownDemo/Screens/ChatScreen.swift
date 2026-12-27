import MarkdownRenderer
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
    /// The messages exist before the first frame. If they are added later, SwiftUI sometimes leaves rows at the end of the lazy
    /// stack hidden on tvOS 27.3. That happens with every UIKit view in the rows, also with a `UILabel`.
    @State private var messages = ChatMessage.samples()
    @State private var reply: StreamingReply?
    @State private var tokensPerSecond = 60.0
    @State private var animation = DemoStreamingAnimation.fade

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
                        .markdownStreamingAnimation(animation.value)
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
        .notice(for: PlannedFeature.allCases)
        .navigationTitle("Chat")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar { toolbar }
        .onChange(of: history) {
            reply = nil
            messages = history == .short ? ChatMessage.samples() : []
        }
        .task(id: history) {
            guard history == .long else { return }
            let generated = await ChatMessage.generatedHistory(count: history.rawValue)
            if !Task.isCancelled { messages = generated }
        }
        .task(id: reply.map(ObjectIdentifier.init)) {
            // The task is cancelled if there is a new answer or the screen disappears.
            await reply?.stream { tokensPerSecond }
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            if let reply, !reply.isFinished {
                Button("Stop", systemImage: "stop.fill") { reply.stop() }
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
                Picker("New Text", selection: $animation) {
                    ForEach(DemoStreamingAnimation.allCases, id: \.self) { Text($0.rawValue) }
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
        MessageRow(role: .assistant) { MarkdownView(reply.source, isComplete: reply.isFinished) }
            .accessibilityIdentifier("streaming-reply")
    }
}

#Preview {
    NavigationStack { ChatScreen() }
}
