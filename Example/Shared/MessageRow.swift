import MarkdownRenderer
import SwiftUI

/// A question in a bubble or an answer over the full width, as usual in chats with a language model.
struct MessageRow<Content: View>: View {
    // MARK: - Public Properties
    let role: ChatMessage.Role
    @ViewBuilder let content: Content

    // MARK: - Subviews
    var body: some View {
        switch role {
        case .user:
            content
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.tint.opacity(0.15), in: .rect(cornerRadius: 18))
                .padding(.leading, 40)
                .frame(maxWidth: .infinity, alignment: .trailing)
        case .assistant:
            content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

extension MessageRow where Content == MarkdownView {
    init(_ message: ChatMessage) {
        self.init(role: message.role) { MarkdownView(message.document) }
    }
}
