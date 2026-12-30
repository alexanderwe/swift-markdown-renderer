#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
import MarkdownRendererCore
import Testing
@testable import MarkdownRenderer

/// Writes images of the view to look at, including the selection and the layers. See ``LayoutSnapshots``.
@MainActor
struct AppKitSnapshots {
    @Test("Writes snapshots of the view", .enabled(if: LayoutSnapshots.directory != nil))
    func writesSnapshotsOfTheView() async throws {
        let size = CGSize(width: 420, height: 1200)
        for (name, source) in [("everything", TestDocuments.everything), ("rtl", TestDocuments.rightToLeft)] {
            // High contrast is missing, because AppKit only offers it while it is turned on in System Settings.
            for appearance in [NSAppearance.Name.aqua, .darkAqua] {
                let stage = TestStage(source, size: size)
                stage.window.appearance = NSAppearance(named: appearance)
                try await stage.settleCompletely()
                write(stage, name: "\(name)-\(appearance.rawValue)")
                stage.window.makeFirstResponder(stage.view)
                stage.view.selectedRange = NSRange(location: 12, length: name == "rtl" ? 180 : 520)
                try await Task.sleep(for: .milliseconds(10))
                write(stage, name: "\(name)-\(appearance.rawValue)-selection")
                stage.window.isActive = false
                stage.view.updateSelectionHighlight()
                write(stage, name: "\(name)-\(appearance.rawValue)-inactive")
            }
        }
    }

    @Test(
        "Writes snapshots of wide code",
        .enabled(if: LayoutSnapshots.directory != nil),
        arguments: [NSScroller.Style.legacy, .overlay],
    )
    func writesSnapshotsOfWideCode(style: NSScroller.Style) async throws {
        let line = WideContentTests.wideLine
        let stage = TestStage("Text\n\n```swift\n\(line)\nshort\n```\n\nText", size: CGSize(width: 420, height: 200))
        stage.view.scrollerStyle = style
        let content = try #require(stage.view.controller.layout.wideContent(ofUnitAt: 1))
        for appearance in [NSAppearance.Name.aqua, .darkAqua] {
            stage.window.appearance = NSAppearance(named: appearance)
            stage.view.controller.scroll(content.id, to: 0)
            try stage.scroll(at: CGPoint(x: content.frame.midX, y: content.frame.midY), x: -100, y: 0)
            try await Task.sleep(for: .milliseconds(200))
            write(stage, name: "wide-code-\(style.rawValue)-\(appearance.rawValue)")
        }
    }

    private func write(_ stage: TestStage, name: String) {
        guard let directory = LayoutSnapshots.directory else { return }
        stage.image().write(to: URL(filePath: directory).appending(path: "appkit-\(name).png"))
    }
}
#endif
