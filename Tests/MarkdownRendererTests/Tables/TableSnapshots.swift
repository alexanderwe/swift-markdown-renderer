#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes images of tables to look at.
///
/// ```sh
/// MARKDOWN_SNAPSHOTS=/tmp/snapshots swift test --filter TableSnapshots
/// ```
@MainActor
struct TableSnapshots {
    private struct Column {
        let source: String
        let style: RenderStyle
        var width: CGFloat = 361
        var selection: NSRange?
    }

    // MARK: - Public Properties
    nonisolated static let directory = ProcessInfo.processInfo.environment["MARKDOWN_SNAPSHOTS"]

    // MARK: - Private Properties
    private static let styles: [(String, any MarkdownTableStyle)] = [
        ("automatic", .automatic), ("grid", .grid), ("striped", .striped), ("plain", .plain), ("custom", InvoiceTableStyle()),
    ]

    // MARK: - Methods
    @Test("Writes all styles in all width modes", .enabled(if: directory != nil), arguments: [TestAppearance.light, .dark])
    func writesAllStyles(appearance: TestAppearance) {
        for (name, style) in Self.styles {
            let columns = [MarkdownTableLayout.scrolls, .wraps, .overflows].map { layout in
                Column(
                    source: [TestTables.small, TestTables.formatted, TestTables.wide].joined(separator: "\n\nText\n\n"),
                    style: RenderStyle(table: style, layout: layout),
                )
            }
            write(columns, appearance: appearance, name: "table-\(name)-\(appearance)")
        }
    }

    @Test("Writes unusual tables", .enabled(if: directory != nil))
    func writesUnusualTables() {
        let oneColumn = "| One |\n|:---:|\n| 1 |\n| |\n| A cell with a text that is a little longer than the others |"
        let header = "| Only | a header |\n|---|---|"
        let empty = "| | |\n|---|---|\n| | |"
        write([MarkdownTableLayout.scrolls, .wraps, .overflows].map { layout in
            Column(
                source: [oneColumn, header, empty, TestTables.generated(rows: 3, columns: 20)].joined(separator: "\n\n***\n\n"),
                style: RenderStyle(table: .automatic, layout: layout),
            )
        }, name: "table-unusual")

        var large = RenderStyle(dynamicTypeSize: .accessibility5)
        #if canImport(AppKit)
        large = RenderStyle(font: .system(size: 53))
        #endif
        write([MarkdownTableLayout.scrolls, .wraps].map { layout in
            large.tableLayout = layout
            return Column(source: TestTables.small + "\n\n***\n\n" + TestTables.wide, style: large)
        }, name: "table-largest")

        var mirrored = RenderStyle(table: .automatic, layout: .scrolls)
        mirrored.layoutDirection = .rightToLeft
        let numbers = "| 1 | 2 | 3 | 4 |\n|--:|---|---|---|\n| 111 | 222 | 333 | 444 |"
        let source = TestTables.rightToLeft + "\n\n" + numbers + "\n\n"
            + TestTables.rightToLeft.replacing("1610", with: "نص أطول بكثير حتى لا يتسع الجدول على الشاشة أبدا")
        write([MarkdownTableLayout.scrolls, .wraps, .overflows].map { layout in
            mirrored.tableLayout = layout
            return Column(source: source, style: mirrored)
        } + [Column(source: source, style: {
            var style = RenderStyle(table: InvoiceTableStyle())
            style.layoutDirection = .rightToLeft
            return style
        }())], name: "table-rtl")

        write([TextAlignment.center, .trailing].map { alignment in
            var style = RenderStyle(table: .grid)
            style.alignment = alignment
            return Column(source: "Text\n\n" + TestTables.small, style: style)
        } + [Column(
            source: "1. Item\n\n   \(TestTables.small.replacing("\n", with: "\n   "))\n2. Next\n\n> Quote\n>\n> "
                + TestTables.small.replacing("\n", with: "\n> "),
            style: RenderStyle(table: .automatic),
        )], name: "table-containers")
    }

    @Test("Writes the highlight of selections", .enabled(if: directory != nil))
    func writesSelections() {
        let source = "A paragraph before the table\n\n\(TestTables.formatted)\n\nA paragraph after the table"
        let text = MarkdownDocument(parsing: source).text as NSString
        func range(from start: String, to end: String) -> NSRange {
            let start = text.range(of: start).location
            return NSRange(location: start, length: NSMaxRange(text.range(of: end)) - start)
        }
        write([
            Column(
                source: source,
                style: RenderStyle(table: .automatic, layout: .wraps),
                selection: range(from: "graph before", to: "A paragraph af"),
            ),
            Column(
                source: source,
                style: RenderStyle(table: InvoiceTableStyle(), layout: .wraps),
                selection: range(from: "text\tStrong", to: "sentence"),
            ),
            Column(
                source: source,
                style: RenderStyle(table: .striped, layout: .wraps),
                selection: range(from: "like and", to: "wrap"),
            ),
        ], name: "table-selection")
    }

    private func write(_ columns: [Column], appearance: TestAppearance = .light, name: String) {
        guard let directory = Self.directory else { return }
        let layouts = columns.map { LayoutEngine.isolated().finishedLayout(LayoutRequest(
            $0.source,
            width: $0.width,
            style: $0.style,
        )) }
        let widths = layouts.map { layout in layout.units.map(\.visibleFrame.width).max() ?? 0 }
        let margin: CGFloat = 16
        let image = TestImage(
            size: CGSize(
                width: widths.reduce(margin) { $0 + $1 + margin },
                height: (layouts.map(\.size.height).max() ?? 0) + 2 * margin,
            ),
            appearance: appearance,
            background: appearance == .dark ? CGColor(gray: 0, alpha: 1) : CGColor(gray: 1, alpha: 1),
        ) { context in
            var x = margin
            for (index, layout) in layouts.enumerated() {
                context.saveGState()
                let left = layout.units.map(\.visibleFrame.minX).min() ?? 0
                context.translateBy(x: x - left, y: margin)
                let area = CGRect(x: left, y: 0, width: widths[index], height: layout.size.height)
                layout.draw(in: context, dirtyRect: area, environment: .test)
                if let selection = columns[index].selection {
                    context.setFillColor(CGColor(red: 0, green: 0.4, blue: 1, alpha: 0.25))
                    layout.selectionRects(for: selection).forEach { context.fill($0) }
                }
                context.restoreGState()
                x += widths[index] + margin
            }
        }
        image.write(to: URL(filePath: directory).appending(path: "\(name).png"))
    }
}
#endif
