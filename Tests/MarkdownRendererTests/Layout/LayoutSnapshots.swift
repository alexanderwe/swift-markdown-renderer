#if !os(watchOS)
import Foundation
import MarkdownRendererCore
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
    // MARK: - Public Properties
    nonisolated static let directory = ProcessInfo.processInfo.environment["MARKDOWN_SNAPSHOTS"]

    // MARK: - Methods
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
        write(TestDocuments.inlineHTML, style: large, name: "inline-html")
        write(TestDocuments.inlineHTML, style: large, appearance: .dark, name: "inline-html-dark")
        write(TestDocuments.inlineHTML, style: RenderStyle(dynamicTypeSize: .accessibility3), name: "inline-html-accessibility3")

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

    @Test("Writes the frames of streaming animations", .enabled(if: directory != nil))
    func writesTheFramesOfStreamingAnimations() {
        guard let directory = Self.directory else { return }
        let source = """
        Text that is **streamed** with `inline code` and a [link](https://example.com) in it.

        - First *item*
        - Second item

        > A quote with several words

        ```
        let code = true
        ```
        """
        let animations: [(String, any MarkdownStreamingAnimation)] = [("fade", .fade), ("rise", .rise)]
        for (name, animation) in animations {
            for appearance in [TestAppearance.light, .dark] {
                // Six words arrive at once, 0.1 seconds apart. Every column is one moment.
                let words = source.split(separator: " ", omittingEmptySubsequences: false)
                var timeline = RevealTimeline(showing: MarkdownDocument(parsing: ""), animation: animation)
                var frames: [(DocumentLayout, [Reveal])] = []
                for (index, count) in stride(from: 6, through: words.count + 5, by: 6).enumerated() {
                    let request = LayoutRequest(words.prefix(count).joined(separator: " "), width: 220)
                    let time = Double(index) / 10
                    timeline.update(to: request.document, at: time)
                    frames.append((
                        LayoutEngine.isolated().finishedLayout(request),
                        timeline.reveals(at: time + 0.05, lineHeight: 20, reducesMotion: false),
                    ))
                }
                let image = TestImage(
                    size: CGSize(width: frames.count * 240, height: 300),
                    appearance: appearance,
                    background: appearance == .dark ? CGColor(gray: 0.1, alpha: 1) : CGColor(gray: 1, alpha: 1),
                ) { context in
                    for (index, frame) in frames.enumerated() {
                        context.saveGState()
                        context.translateBy(x: CGFloat(index * 240 + 10), y: 10)
                        var environment = DrawingEnvironment.test
                        environment.reveals = frame.1
                        let rect = CGRect(x: 0, y: 0, width: 220, height: frame.0.size.height)
                        frame.0.draw(in: context, dirtyRect: rect, environment: environment)
                        context.restoreGState()
                    }
                }
                image.write(to: URL(filePath: directory).appending(path: "streaming-\(name)-\(appearance).png"))
            }
        }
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
