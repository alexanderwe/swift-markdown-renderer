#if !os(watchOS)
import CoreGraphics
import MarkdownRendererCore
import SwiftUI
import Testing
@testable import MarkdownRenderer

@Suite(.timeLimit(.minutes(1)))
@MainActor
struct PreparationTests {
    // MARK: - Private Properties
    /// Other tests fill the shared cache at the same time.
    private let engine = LayoutEngine.isolated()

    // MARK: - Methods
    /// Far more than what can be laid out before the first drawing. The number makes the text unique, because the cache is
    /// shared.
    private static func document(_ number: Int) -> MarkdownDocument {
        MarkdownDocument(parsing: (0 ..< 500).map { index in
            "Paragraph \(index) of document \(number) with *some* words that need more than a single line in a narrow view."
        }.joined(separator: "\n\n"))
    }

    private func controller(_ document: MarkdownDocument, _ environment: EnvironmentValues) -> DocumentController {
        let controller = DocumentController(document: document, style: RenderStyle(environment), engine: engine)
        controller.showArea(CGRect(x: 0, y: 0, width: 300, height: 600))
        return controller
    }

    @Test("A prepared document is complete in the first layout, and has its real size from the beginning")
    func preparedDocumentsAreComplete() async {
        var environment = EnvironmentValues()
        environment.font = .system(size: 16)
        let (prepared, other) = (Self.document(1), Self.document(2))
        await prepared.prepareLayout(width: 300, in: environment, engine: engine)

        let first = controller(prepared, environment)
        let size = first.size(fitting: 300)
        first.updateLayout(width: 300)
        #expect(first.layout.isComplete && first.layout.size.height == size.height)
        // The same without preparation, and with another font.
        for (document, size) in [(other, 16.0), (prepared, 19.0)] {
            environment.font = .system(size: size)
            let controller = controller(document, environment)
            controller.updateLayout(width: 300)
            #expect(!controller.layout.isComplete)
        }
    }

    @Test("A platform view prepares other documents with its own settings")
    func platformViewsPrepareDocuments() async {
        let view = MarkdownTextView(frame: .zero)
        view.font = .systemFont(ofSize: 15)
        // Views use the shared cache, and other tests can fill it before the view looks for the result.
        var isComplete = false
        for number in 3 ..< 40 where !isComplete {
            let document = Self.document(number)
            await view.prepareLayout(for: document, width: 300)
            #expect(view.document != document)
            view.document = document
            view.controller.updateLayout(width: 300)
            isComplete = view.controller.layout.isComplete
        }
        #expect(isComplete)
    }

    @Test("Formulas are prepared as well")
    func formulasArePrepared() async {
        let store = AttachmentStore()
        let document = MarkdownDocument(parsing: (0 ..< 60).map { "The sum is $x_{\($0)}+y$" }.joined(separator: "\n\n"))
        func controller() -> DocumentController {
            DocumentController(document: document, engine: engine, attachmentStore: store, mathRenderer: StubMathRenderer())
        }
        await controller().prepareLayout(width: 300)
        let layouts = engine.cache.statistics.layouts
        let shown = controller()
        shown.updateLayout(width: 300)
        #expect(shown.layout.isComplete && engine.cache.statistics.layouts == layouts)
        #expect(shown.layout.units.flatMap { $0.content?.attachments ?? [] }.count { !$0.isPlaceholder } == 60)
    }
}
#endif
