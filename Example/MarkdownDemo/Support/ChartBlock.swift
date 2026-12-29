import Charts
import MarkdownRenderer
import SwiftUI

/// Shows a code block in the language `chart` as a bar chart. Every line has a name and a number, such as `Mon: 3`.
struct ChartBlock: View {
    private struct Entry: Identifiable {
        let id: Int
        let name: String
        let value: Double
    }

    // MARK: - State Properties
    @State private var showsValues = false

    // MARK: - Private Properties
    private let entries: [Entry]
    private let isComplete: Bool

    // MARK: - Initializers
    init(_ block: MarkdownCustomBlock<MarkdownCodeBlock>) {
        // The last line can still be missing its number while the text is being received.
        self.entries = block.content.code.split(separator: "\n").enumerated().compactMap { index, line in
            let parts = line.split(separator: ":")
            guard parts.count == 2, let value = Double(parts[1].trimmingCharacters(in: .whitespaces)) else { return nil }
            return Entry(id: index, name: String(parts[0]), value: value)
        }
        self.isComplete = block.isComplete
    }

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Chart(entries) { entry in
                BarMark(x: .value("Name", entry.name), y: .value("Value", entry.value), width: .fixed(24))
                    .clipShape(.rect(topLeadingRadius: 4, topTrailingRadius: 4))
            }
            .frame(height: 160)
            if showsValues {
                ForEach(entries) { entry in
                    LabeledContent(entry.name) { Text(entry.value, format: .number) }
                }
            }
            HStack {
                Button(showsValues ? "Hide Values" : "Show Values") { showsValues.toggle() }
                    .buttonStyle(.bordered)
                if !isComplete { ProgressView().controlSize(.small) }
            }
        }
        .padding()
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 12))
    }
}
