#if !os(watchOS)
import Foundation
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Writes images of the styles to look at, see ``LayoutSnapshots``.
@MainActor
struct CodeBlockSnapshots {
    /// Every property of the appearance is different from the standard.
    struct TerminalStyle: MarkdownCodeBlockStyle {
        func codeBlockAppearance(configuration _: CodeBlockConfiguration) -> MarkdownCodeBlockAppearance {
            MarkdownCodeBlockAppearance(
                background: .black,
                border: MarkdownStroke(color: .green, width: 2),
                cornerRadius: 6,
                padding: EdgeInsets(16),
                textColor: .green,
                header: MarkdownCodeBlockAppearance.Header(
                    background: .gray.opacity(0.4),
                    color: .white,
                    separator: MarkdownStroke(color: .green),
                ),
            )
        }
    }

    // MARK: - Public Properties
    static let source = """
    Text before the code.

    ```swift
    let greeting = "Hello, world!"
    show(greeting)
    ```

    ```
    no language
    ```

    - Item
      ```a-language-with-a-very-long-name-that-does-not-fit-at-all
      code in a list
      ```
    """

    // MARK: - Methods
    @Test("Writes snapshots of the styles", .enabled(if: LayoutSnapshots.directory != nil))
    func writesSnapshots() {
        let styles: [(String, any MarkdownCodeBlockStyle)] = [
            ("automatic", .automatic), ("plain", .plain), ("terminal", TerminalStyle()),
        ]
        for (name, codeBlockStyle) in styles {
            for appearance in [TestAppearance.light, .dark] {
                for (suffix, size, direction) in [("", 17.0, LayoutDirection.leftToRight), ("-large-rtl", 40, .rightToLeft)] {
                    var style = RenderStyle(font: .system(size: size))
                    style.codeBlockStyle = codeBlockStyle
                    style.layoutDirection = direction
                    let layout = LayoutEngine.isolated().finishedLayout(LayoutRequest(Self.source, style: style))
                    let image = TestImage(
                        size: CGSize(width: 380, height: layout.size.height + 20),
                        appearance: appearance,
                        background: CGColor(gray: appearance == .dark ? 0.1 : 1, alpha: 1),
                    ) { context in
                        context.translateBy(x: 10, y: 10)
                        layout.draw(in: context, dirtyRect: CGRect(origin: .zero, size: layout.size), environment: .test)
                    }
                    guard let directory = LayoutSnapshots.directory else { return }
                    let file = "code-\(name)-\(appearance)\(suffix).png"
                    image.write(to: URL(filePath: directory).appending(path: file))
                }
            }
        }
    }

    #if os(macOS)
    @Test("Writes snapshots of the view for macOS, which contains the buttons", .enabled(if: LayoutSnapshots.directory != nil))
    func writesSnapshotsOfTheView() throws {
        for (name, style) in [("automatic", .automatic), ("terminal", TerminalStyle())] as [(
            String,
            any MarkdownCodeBlockStyle,
        )] {
            let stage = TestStage("")
            stage.view.pasteboard = .withUniqueName()
            stage.view.codeBlockStyle = style
            stage.view.document = MarkdownDocument(parsing: Self.source)
            stage.window.layoutIfNeeded()
            stage.view.copyButtons.values.min { $0.frame.minY < $1.frame.minY }?.performClick(nil)
            let directory = try #require(LayoutSnapshots.directory)
            stage.image().write(to: URL(filePath: directory).appending(path: "code-mac-\(name).png"))
        }
    }
    #endif
}
#endif
