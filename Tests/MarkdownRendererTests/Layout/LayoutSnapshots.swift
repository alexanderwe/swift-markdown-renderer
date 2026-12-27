#if !os(watchOS)
import Foundation
import MarkdownCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes images to look at. Passing tests do not prove that a document looks right.
///
/// ```sh
/// MARKDOWN_SNAPSHOTS=/tmp/snapshots swift test --filter LayoutSnapshots
/// ```
@MainActor
struct LayoutSnapshots {
    nonisolated static let directory = ProcessInfo.processInfo.environment["MARKDOWN_SNAPSHOTS"]

    @Test("Writes snapshots of representative documents", .enabled(if: directory != nil))
    func writesSnapshotsOfRepresentativeDocuments() {
        let large = RenderStyle(font: .system(size: 17), dynamicTypeSize: .large)
        write(TestDocuments.everything, style: large, name: "everything-light")
        write(TestDocuments.everything, style: large, appearance: .dark, name: "everything-dark")
        write(TestDocuments.everything, style: RenderStyle(font: .system(size: 34)), name: "everything-xxl")
        write(TestDocuments.everything, style: RenderStyle(dynamicTypeSize: .accessibility3), name: "everything-accessibility3")
        write(TestDocuments.rightToLeft, style: RenderStyle(dynamicTypeSize: .accessibility3), name: "rtl-accessibility3")
        write(TestDocuments.rightToLeft, style: large, name: "rtl")
        write(TestDocuments.scripts, style: large, name: "scripts")
        write(TestDocuments.oddities, style: large, name: "oddities")

        var mirrored = large
        mirrored.layoutDirection = .rightToLeft
        write("1. 12345\n2. `code`\n\n> 1 + 1 = 2\n\n---\n\n```\ncode\n```", style: mirrored, name: "mirrored")

        for (name, font) in [
            ("georgia", Font.custom("Georgia", size: 17)), ("papyrus", .custom("Papyrus", size: 17)),
            ("rounded", .system(size: 17, design: .rounded)), ("serif", .system(size: 17, design: .serif)),
        ] {
            write(TestDocuments.everything, style: RenderStyle(font: font), name: "font-\(name)")
        }

        var spaced = large
        spaced.lineSpacing = 8
        spaced.alignment = .center
        write(TestDocuments.everything, style: spaced, name: "centered-spaced")
    }

    private func write(_ source: String, style: RenderStyle, appearance: TestAppearance = .light, name: String) {
        guard let directory = Self.directory else { return }
        let request = LayoutRequest(source, style: style)
        let layout = LayoutEngine.isolated().finishedLayout(request)
        let margin: CGFloat = 16
        let image = TestImage(
            size: CGSize(width: layout.width + 2 * margin, height: layout.size.height + 2 * margin),
            appearance: appearance,
            background: appearance == .dark ? CGColor(gray: 0.1, alpha: 1) : CGColor(gray: 1, alpha: 1),
        ) { context in
            context.translateBy(x: margin, y: margin)
            layout.draw(
                in: context,
                dirtyRect: CGRect(x: 0, y: 0, width: layout.width, height: layout.size.height),
                environment: .test,
            )
        }
        image.write(to: URL(filePath: directory).appending(path: "\(name).png"))
    }
}
#endif
