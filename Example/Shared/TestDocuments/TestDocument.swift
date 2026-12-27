import Foundation

/// The Markdown documents that are part of the app and the benchmarks.
enum TestDocument: String, CaseIterable, Identifiable, Sendable {
    case longAnswer = "long-answer"
    case tables = "table-heavy"
    case code = "code-heavy"
    case bidirectional = "bidirectional-and-emoji"
    case tortureTest = "torture-test"

    /// Short answers as they appear in a chat.
    static let chatReplies = markdown(named: "chat-replies")
        .components(separatedBy: "<!-- next reply -->")
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

    var id: Self { self }

    var title: String {
        switch self {
        case .longAnswer: "Long Answer"
        case .tables: "Many Tables"
        case .code: "Much Code"
        case .bidirectional: "Right-to-Left and Emoji"
        case .tortureTest: "Torture Test"
        }
    }

    var source: String { markdown(named: rawValue) }
}

/// Reads a Markdown file that is bundled with the app or the command line tool.
func markdown(named name: String) -> String {
    #if SWIFT_PACKAGE
    let bundle = Bundle.module
    #else
    let bundle = Bundle.main
    #endif
    guard let url = bundle.url(forResource: name, withExtension: "md"),
          let source = try? String(contentsOf: url, encoding: .utf8)
    else {
        preconditionFailure("\(name).md is not part of the bundle.")
    }
    return source
}
