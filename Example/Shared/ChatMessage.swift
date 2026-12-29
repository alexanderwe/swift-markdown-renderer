import MarkdownRenderer

/// A message with its parsed text, so that scrolling does not have to parse anything.
struct ChatMessage: Identifiable, Equatable, Sendable {
    enum Role: Sendable {
        case user
        case assistant
    }

    // MARK: - Public Properties
    let id: Int
    let role: Role
    let document: MarkdownDocument

    // MARK: - Methods
    static func == (lhs: Self, rhs: Self) -> Bool {
        // The text of a message never changes, and comparing it would take time while scrolling.
        lhs.id == rhs.id
    }
}

extension ChatMessage {
    /// Creates a conversation that is the same every time.
    ///
    /// The conversation is generated in independent parts, so all processor cores can work on it.
    @concurrent
    static func generatedHistory(count: Int) async -> [ChatMessage] {
        let partSize = 250
        return await withTaskGroup(of: [ChatMessage].self) { group in
            for start in stride(from: 0, to: count, by: partSize) {
                group.addTask {
                    var generator = DocumentGenerator(seed: UInt64(start) + 1)
                    return (start ..< min(start + partSize, count)).map { id in
                        let isQuestion = id.isMultiple(of: 2)
                        let source = isQuestion ? generator.question() : generator.answer()
                        return ChatMessage(
                            id: id,
                            role: isQuestion ? .user : .assistant,
                            document: MarkdownDocument(parsing: source),
                        )
                    }
                }
            }
            var messages: [ChatMessage] = []
            messages.reserveCapacity(count)
            for await part in group {
                messages += part
            }
            return messages.sorted { $0.id < $1.id }
        }
    }

    /// The short answers that are part of the app, with a question before each of them.
    static func samples() -> [ChatMessage] {
        var generator = DocumentGenerator(seed: 7)
        return TestDocument.chatReplies.enumerated().flatMap { index, reply in
            [
                ChatMessage(id: index * 2, role: .user, document: MarkdownDocument(parsing: generator.question())),
                ChatMessage(id: index * 2 + 1, role: .assistant, document: MarkdownDocument(parsing: reply)),
            ]
        }
    }
}
