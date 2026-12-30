#if os(macOS)
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes pictures of documents with views of the app. See ``LayoutSnapshots``.
@MainActor
struct CustomBlockSnapshots {
    // MARK: - Private Properties
    private static let source = """
    Before the bars with some words, so that there is a line break somewhere in this text.

    ```bars
    3 5 2 6 4
    ```

    - An item

      ```note
      In a list
      ```
    - ```note
      First in an item
      ```

    > ```note
    > In a quote
    > ```

    | a | b |
    |---|---|
    | 1 | 2 |

    $$
    x^2 + y^2
    $$

    After all of it.
    """

    // MARK: - Methods
    @Test(
        "Writes snapshots of documents with custom blocks",
        .enabled(if: LayoutSnapshots.directory != nil),
        .timeLimit(.minutes(1)),
    )
    func writesSnapshotsOfDocumentsWithCustomBlocks() async throws {
        let size = CGSize(width: 380, height: 640)
        try await write(Picture(text: MarkdownView(Self.source)), size: size, name: "custom-light")
        try await write(Picture(text: MarkdownView(Self.source)), size: size, scheme: .dark, name: "custom-dark")
        let rightToLeft = "שלום עולם\n\n```bars\n3 5 2 6 4\n```\n\n- שלום\n\n  ```note\n  שלום\n  ```\n- ```note\n  שלום\n  ```"
        try await write(Picture(text: MarkdownView(rightToLeft)), size: size, name: "custom-rtl")
        let large = Picture(text: MarkdownView(Self.source), fontSize: 40)
        try await write(large, size: CGSize(width: 380, height: 1300), name: "custom-large-text")
        let partial = String(Self.source.prefix(100))
        try await write(Picture(text: MarkdownView(partial, isComplete: false)), size: size, name: "custom-receiving")
        let selected = Picture(text: MarkdownView(Self.source), selection: NSRange(location: 7, length: 110))
        try await write(selected, size: size, name: "custom-selected")

        let watch = Picture(text: StackedDocument(document: MarkdownDocument(parsing: Self.source)), fontSize: 16)
        try await write(watch, size: CGSize(width: 200, height: 640), scheme: .dark, name: "custom-watch")
        let mirrored = Picture(text: StackedDocument(document: MarkdownDocument(parsing: rightToLeft)), fontSize: 16)
        try await write(mirrored, size: CGSize(width: 200, height: 400), scheme: .dark, name: "custom-watch-rtl")
    }

    private func write(_ view: some View, size: CGSize, scheme: ColorScheme = .light, name: String) async throws {
        let host = HostedView(view.environment(\.colorScheme, scheme), size: size)
        host.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        for _ in 0 ..< 10 {
            host.layOut()
            try await Task.sleep(for: .milliseconds(20))
        }
        try host.writeSnapshot(to: URL(filePath: LayoutSnapshots.directory ?? "/tmp").appending(path: "\(name).png"))
    }
}

private struct Picture<Text: View>: View {
    // MARK: - Public Properties
    let text: Text
    var fontSize: CGFloat = 17
    var selection: NSRange?

    // MARK: - Subviews
    var body: some View {
        text
            .markdownBlockView(for: .codeBlock(language: "bars")) { Bars(block: $0) }
            .markdownBlockView(for: .codeBlock(language: "note")) { block in
                Label(block.content.code, systemImage: "note.text")
                    .padding(8)
                    .background(.yellow.opacity(0.3), in: .capsule)
            }
            .markdownBlockView(for: .table) { block in
                SwiftUI.Text("A table with \(block.content.rows.count) row").padding(8).border(.red)
            }
            .markdownBlockView(for: .math) { block in SwiftUI.Text(block.content).padding(8).border(.green) }
            .markdownSelection(.constant(selection))
            .font(.system(size: fontSize))
            .padding(10)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(.background)
    }
}

private struct Bars: View {
    // MARK: - Public Properties
    let block: MarkdownCustomBlock<MarkdownCodeBlock>

    // MARK: - Subviews
    var body: some View {
        VStack(alignment: .leading) {
            HStack(alignment: .bottom) {
                ForEach(Array(block.content.code.split(separator: " ").enumerated()), id: \.offset) { _, value in
                    Rectangle().fill(.tint).frame(height: 15 * (Double(value) ?? 0))
                }
            }
            Text(block.isComplete ? "Complete" : "Receiving …")
        }
        .padding()
        .background(.quaternary, in: .rect(cornerRadius: 12))
    }
}
#endif
