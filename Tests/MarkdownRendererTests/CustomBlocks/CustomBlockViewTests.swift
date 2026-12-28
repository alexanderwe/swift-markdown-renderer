#if !os(watchOS)
import MarkdownCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

/// Views of the app in a ``MarkdownView``.
@Suite(.timeLimit(.minutes(1)))
@MainActor
struct CustomBlockViewTests {
    /// Remembers what the views were created with.
    @Observable
    final class Recorder {
        var contents: [String] = []
        var height: CGFloat = 80
        var value = ""
    }

    private struct Diagram: View {
        let block: MarkdownCustomBlock<MarkdownCodeBlock>
        let recorder: Recorder
        @Environment(\.testValue) private var testValue
        @Environment(\.font) private var font

        var body: some View {
            recorder.contents.append(block.content.code)
            recorder.value = testValue
            return Color.orange.frame(width: 120, height: recorder.height)
        }
    }

    @Test("Shows the view instead of the code")
    func showsTheViewInsteadOfTheCode() throws {
        let recorder = Recorder()
        let host = HostedView(
            MarkdownView("Before\n\n```Mermaid\na\nb\n```\n\nAfter")
                .markdownBlockView(for: .codeBlock(language: "mermaid")) { Diagram(block: $0, recorder: recorder) }
                .environment(\.testValue, "outside"),
        )
        let layout = try #require(host.textView?.controller.layout)
        print("LAYOUT", layout.units.map(\.frame), layout.size, recorder.contents, recorder.value, host.textView!.frame)
        host.content = host.content
        recorder.height = 200
        host.layOut()
        print("LAYOUT", host.textView!.controller.layout.units.map(\.frame), host.textView!.frame)
    }
}

extension EnvironmentValues {
    @Entry fileprivate var testValue = ""
}
#endif
