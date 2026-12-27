import MarkdownRenderer
import SwiftUI

/// Selects text with buttons and shows what is selected.
///
/// The ranges refer to the rendered text of the document and not to the Markdown source.
struct SelectionScreen: View {
    private struct Target: Identifiable {
        let title: String
        let text: String

        var id: String { title }
    }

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

    @State private var selection: NSRange?
    @State private var pastedText = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                MarkdownView(Self.document)
                    .markdownSelection($selection)
                Divider()
                controls
                status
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
            #if !os(tvOS)
            // Shows what other apps receive.
            TextField("Paste copied text here", text: $pastedText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("pasted-text")
            #endif
        }
    }

    private func selectionButton(_ title: String, range: NSRange?) -> some View {
        Button { selection = range } label: {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    private func range(of text: String) -> NSRange? {
        let range = (Self.document.text as NSString).range(of: text)
        return range.location == NSNotFound ? nil : range
    }
}

#Preview {
    NavigationStack { SelectionScreen() }
}
