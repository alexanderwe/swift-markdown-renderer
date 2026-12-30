#if os(macOS) && DEBUG
import AppKit
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes images of the watchOS view, which is easier to look at on a Mac. See ``LayoutSnapshots``.
@MainActor
struct SwiftUISnapshots {
    @Test("Writes snapshots of the view for watchOS", .enabled(if: LayoutSnapshots.directory != nil))
    func writesSnapshotsOfTheViewForWatchOS() throws {
        try write(StackedDocument(document: MarkdownDocument(parsing: TestDocuments.everything)), name: "watch-everything")
        try write(
            StackedDocument(document: MarkdownDocument(parsing: TestDocuments.everything)),
            colorScheme: .dark,
            name: "watch-everything-dark",
        )
        try write(StackedDocument(document: MarkdownDocument(parsing: TestDocuments.rightToLeft)), name: "watch-rtl")
        try write(StackedDocument(document: MarkdownDocument(parsing: TestDocuments.oddities)), name: "watch-oddities")
        try write(StackedDocument(document: MarkdownDocument(parsing: TestDocuments.inlineHTML)), name: "watch-inline-html")
        try write(
            StackedDocument(document: MarkdownDocument(parsing: "Hello מה שלומך?\n\n" + TestDocuments.rightToLeft)),
            name: "watch-mixed",
        )
        let code =
            MarkdownDocument(parsing: "# Heading `iii`\n\nText with `code iii` and **`iii`**\n\n```\niii = WWW\n```\n\n$x_iii$")
        try write(StackedDocument(document: code).fontDesign(.serif), name: "watch-serif")
        try write(StackedDocument(document: code).fontDesign(.default).bold(), name: "watch-bold")
        let blocks = StackedDocument(document: MarkdownDocument(parsing: CodeBlockSnapshots.source))
        try write(blocks, name: "watch-code")
        try write(
            blocks.markdownCodeBlockStyle(CodeBlockSnapshots.TerminalStyle()),
            colorScheme: .dark,
            name: "watch-code-terminal",
        )
        let table = """
        | Product | Price | A much longer description |
        |:--------|------:|:-------------------------:|
        | Pencil | 1 € | It writes and can be erased, but only as long as it is sharp |
        | Lamp | 39 € | **Bright** |
        """
        let tables = VStack(alignment: .leading, spacing: 16) {
            StackedDocument(document: MarkdownDocument(parsing: "| A | B |\n|--|--:|\n| 1 | 2 |\n| 3 | 4 |"))
            StackedDocument(document: MarkdownDocument(parsing: table)).markdownTableStyle(.grid).markdownTableLayout(.wraps)
            StackedDocument(document: MarkdownDocument(parsing: table)).markdownTableStyle(.striped)
                .markdownTableLayout(.overflows)
        }
        try write(tables, name: "watch-tables")
        // An image cannot contain a scroll view.
        let sources = [TestTables.small, TestTables.generated(rows: 14, columns: 2), TestTables.formatted, TestTables.rightToLeft]
        let document = MarkdownDocument(parsing: sources.joined(separator: "\n\n"))
        for colorScheme in [ColorScheme.light, .dark] {
            let styles: [any MarkdownTableStyle] = [.automatic, .grid, .striped, .plain, InvoiceTableStyle()]
            let views = HStack(alignment: .top, spacing: 16) {
                ForEach(styles.indices, id: \.self) { index in
                    AnyView(StackedDocument(document: document).markdownTableStyle(styles[index]))
                        .markdownTableLayout(.wraps)
                        .frame(width: 260, alignment: .leading)
                }
            }
            try write(views, width: 1364, colorScheme: colorScheme, name: "watch-table-styles-\(colorScheme)")
        }
    }

    private func write(_ view: some View, width: CGFloat = 200, colorScheme: ColorScheme = .light, name: String) throws {
        let directory = try #require(LayoutSnapshots.directory)
        let renderer = ImageRenderer(
            content: view
                .frame(width: width, alignment: .leading)
                .padding()
                .background(colorScheme == .dark ? .black : .white)
                .environment(\.colorScheme, colorScheme),
        )
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
        try data?.write(to: URL(filePath: directory).appending(path: "\(name).png"))
    }
}
#endif
