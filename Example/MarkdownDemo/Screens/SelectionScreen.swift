import MarkdownRenderer
import SwiftUI

/// Selects text with buttons, shows what is selected and adds commands to the menu for selected text.
///
/// The ranges refer to the rendered text of the document and not to the Markdown source.
struct SelectionScreen: View {
    private struct Target: Identifiable {
        let title: String
        let text: String

        var id: String { title }
    }

    // MARK: - State Properties
    @State private var selection: NSRange?
    @State private var highlights: [NSRange] = []
    @State private var quotes: [String] = []

    // MARK: - Private Properties
    private static let document = MarkdownDocument(parsing: """
    # Text selection

    A selection can start in a paragraph and end in **another block**.

    | City | Country |
    |:-----|:--------|
    | Lisbon | Portugal |
    | Oslo | Norway |

    ```swift
    let answer = 42
    ```

    The last paragraph.
    """)

    private static let targets = [
        Target(title: "Heading", text: "Text selection"),
        Target(title: "Strong Text", text: "another block"),
        Target(title: "Table Cell", text: "Portugal"),
        Target(title: "Code", text: "let answer = 42"),
    ]

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                MarkdownView(Self.document)
                    .markdownSelection($selection)
                    .markdownHighlights(highlights.map { MarkdownHighlight($0) })
                    .markdownEditMenu(menu: menuItems)
                Divider()
                controls
                status
                quoteList
            }
            .padding()
            .readableWidth()
        }
        .navigationTitle("Selection")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
    }

    private var controls: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 130))], spacing: 10) {
            ForEach(Self.targets) { target in
                selectionButton(target.title, range: range(of: target.text))
            }
            selectionButton("Everything", range: NSRange(location: 0, length: Self.document.text.utf16.count))
            selectionButton("Nothing", range: nil)
        }
    }

    private var status: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("Selected range", value: selection.map { "\($0.location) ..< \($0.upperBound)" } ?? "None")
                .accessibilityIdentifier("selected-range")
            if let selection {
                Text((Self.document.text as NSString).substring(with: selection))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.quaternary, in: .rect(cornerRadius: 8))
            }
        }
    }

    @ViewBuilder private var quoteList: some View {
        if quotes.isEmpty {
            Text("Select text and choose “Quote” or “Highlight” in the menu.")
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(quotes.indices, id: \.self) { index in
                    Label(quotes[index], systemImage: "text.quote")
                        .accessibilityIdentifier("quote-\(index)")
                }
            }
        }
    }

    private func selectionButton(_ title: String, range: NSRange?) -> some View {
        Button { selection = range } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    // MARK: - Methods
    /// The commands next to those of the system. They can depend on the selection and on the state of the screen.
    @MarkdownMenuBuilder
    private func menuItems(for selection: MarkdownTextSelection) -> MarkdownMenuContent {
        MarkdownMenuButton("Quote", systemImage: "text.quote") {
            quotes.append(selection.plainText)
        }
        if highlights.contains(where: { NSIntersectionRange($0, selection.range).length > 0 }) {
            MarkdownMenuButton("Remove Highlight", systemImage: "eraser", role: .destructive) {
                highlights.removeAll { NSIntersectionRange($0, selection.range).length > 0 }
            }
        } else {
            MarkdownMenuButton("Highlight", systemImage: "highlighter") {
                highlights.append(selection.range)
            }
        }
        MarkdownMenu("Quote As", systemImage: "textformat") {
            MarkdownMenuButton("Uppercase") { quotes.append(selection.plainText.localizedUppercase) }
            MarkdownMenuButton("Lowercase") { quotes.append(selection.plainText.localizedLowercase) }
        }
    }

    private func range(of text: String) -> NSRange? {
        let range = (Self.document.text as NSString).range(of: text)
        return range.location == NSNotFound ? nil : range
    }
}

#Preview {
    NavigationStack { SelectionScreen() }
}
