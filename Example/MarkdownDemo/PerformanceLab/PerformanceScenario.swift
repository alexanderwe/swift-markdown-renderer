/// The scenarios of the Performance Lab in the order they run.
enum PerformanceScenario: Hashable, Identifiable {
    case control
    case firstDisplay
    case largeDocument
    case streaming(tokensPerSecond: Int)
    case streamingCode
    case scrollingChat
    case scrollingList
    case scrollingCode

    static let all: [PerformanceScenario] = [
        .control,
        .firstDisplay,
        .largeDocument,
        .streaming(tokensPerSecond: 30),
        .streaming(tokensPerSecond: 100),
        .streaming(tokensPerSecond: 400),
        .streamingCode,
        .scrollingChat,
        .scrollingList,
        .scrollingCode,
    ]

    /// The name in the report.
    var id: String {
        switch self {
        case .control: "control"
        case .firstDisplay: "first-display"
        case .largeDocument: "large-document"
        case let .streaming(rate): "streaming-\(rate)"
        case .streamingCode: "streaming-code"
        case .scrollingChat: "scrolling-chat"
        case .scrollingList: "scrolling-list"
        case .scrollingCode: "scrolling-code"
        }
    }

    var title: String {
        switch self {
        case .control: "Control"
        case .firstDisplay: "First Display"
        case .largeDocument: "1 MB Document"
        case let .streaming(rate): "Streaming, \(rate) Tokens/s"
        case .streamingCode: "Streaming Code"
        case .scrollingChat: "Scrolling 10,000 Messages"
        case .scrollingList: "Scrolling a Long List"
        case .scrollingCode: "Scrolling Code"
        }
    }

    var explanation: String {
        switch self {
        case .control:
            "Scrolls 10,000 rows with a single word and no Markdown. This is what the lab itself costs."
        case .firstDisplay:
            "Shows 12 different messages of 20 KB each, one after the other, parsed in advance. Then shows 12 more that are also laid out in advance."
        case .largeDocument:
            "Parses and shows a new document of 1 MB three times."
        case .streaming:
            "Appends to an answer that already has 10 KB. There is at most one update per frame."
        case .streamingCode:
            "Appends 100 tokens per second to a code block that already has about 700 lines."
        case .scrollingChat:
            "Scrolls at 4,000 points per second: down from the start, down from the middle and up from the end."
        case .scrollingList:
            "The same movement through a single document with a list of 5,000 items."
        case .scrollingCode:
            "The same movement through a single document with 1,500 different code blocks."
        }
    }
}
