/// The scenarios of the Performance Lab in the order they run.
enum PerformanceScenario: Hashable, Identifiable {
    case control
    case firstDisplay
    case largeDocument
    case streaming(tokensPerSecond: Int)
    case scrollingChat
    case scrollingList

    static let all: [PerformanceScenario] = [
        .control,
        .firstDisplay,
        .largeDocument,
        .streaming(tokensPerSecond: 30),
        .streaming(tokensPerSecond: 100),
        .streaming(tokensPerSecond: 400),
        .scrollingChat,
        .scrollingList,
    ]

    /// The name in the report.
    var id: String {
        switch self {
        case .control: "control"
        case .firstDisplay: "first-display"
        case .largeDocument: "large-document"
        case let .streaming(rate): "streaming-\(rate)"
        case .scrollingChat: "scrolling-chat"
        case .scrollingList: "scrolling-list"
        }
    }

    var title: String {
        switch self {
        case .control: "Control"
        case .firstDisplay: "First Display"
        case .largeDocument: "1 MB Document"
        case let .streaming(rate): "Streaming, \(rate) Tokens/s"
        case .scrollingChat: "Scrolling 10,000 Messages"
        case .scrollingList: "Scrolling a Long List"
        }
    }

    var explanation: String {
        switch self {
        case .control:
            "Scrolls 10,000 rows with a single word and no Markdown. This is what the lab itself costs."
        case .firstDisplay:
            "Shows 12 different messages of 20 KB each, one after the other. They are parsed before. Then 12 that are laid out before, too."
        case .largeDocument:
            "Parses and shows a new document of 1 MB three times."
        case .streaming:
            "Appends to an answer that already has 10 KB. There is at most one update per frame."
        case .scrollingChat:
            "Scrolls at 4,000 points per second: down from the start, down from the middle and up from the end."
        case .scrollingList:
            "The same movement through a single document with a list of 5,000 items."
        }
    }
}
