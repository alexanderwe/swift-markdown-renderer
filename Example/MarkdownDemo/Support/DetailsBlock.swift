import MarkdownRenderer
import SwiftUI

/// Shows the HTML element `details`. Its text appears after a tap on the summary.
struct DetailsBlock: View {
    // MARK: - State Properties
    @State private var isExpanded = false

    // MARK: - Private Properties
    private let summary: String
    private let text: String

    // MARK: - Initializers
    init(_ block: MarkdownCustomBlock<String>) {
        // The end can still be missing while the text is being received.
        let parts = block.content.split(separator: "</summary>", maxSplits: 1)
        self.summary = Self.text(of: parts.first ?? "")
        self.text = parts.count > 1 ? Self.text(of: parts[1]) : ""
    }

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(summary, systemImage: isExpanded ? "chevron.down" : "chevron.right") { isExpanded.toggle() }
                .buttonStyle(.borderless)
            if isExpanded {
                Text(text)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }

    // MARK: - Methods
    /// Leaves out all tags. This is enough for the example, but it is not a parser for HTML.
    private static func text(of html: Substring) -> String {
        html.replacing(/<[^>]*>?/, with: "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
