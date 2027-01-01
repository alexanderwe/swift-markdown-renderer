#if !os(watchOS)
import MarkdownRendererCore
import SwiftUI

/// Shows a document with the view of the platform.
struct DocumentView: View {
    // MARK: - Environment Properties
    @Environment(\.redactionReasons) private var redactionReasons

    // MARK: - Public Properties
    let document: MarkdownDocument
    let animatesChanges: Bool

    // MARK: - Subviews
    var body: some View {
        // Most views are never redacted, so they should not pay for an overlay.
        if redactionReasons.contains(.placeholder) {
            // Hiding the view keeps its size. It also turns off its links, its selection and its accessibility elements.
            textView
                .hidden()
                .overlay { RedactedDocument(document: document) }
        } else {
            textView
        }
    }

    private var textView: some View {
        HostedTextView(document: document, animatesChanges: animatesChanges)
    }
}

/// Covers the text with bars, like SwiftUI does for a redacted `Text`.
private struct RedactedDocument: View {
    // MARK: - Environment Properties
    @Environment(\.self) private var environment

    // MARK: - Public Properties
    let document: MarkdownDocument

    // MARK: - Subviews
    var body: some View {
        GeometryReader { geometry in
            let layout = layout(size: geometry.size)
            Path { path in
                for rect in layout.textRects(for: NSRange(location: 0, length: document.textLength)) {
                    path.addRoundedRect(in: rect.insetBy(dx: 0, dy: rect.height * 0.1), cornerSize: CGSize(width: 4, height: 4))
                }
            }
            .fill(.quaternary)
        }
    }

    // MARK: - Methods
    private func layout(size: CGSize) -> DocumentLayout {
        LayoutEngine.shared.layout(
            LayoutRequest(
                document: document,
                width: size.width,
                style: RenderStyle(environment),
                visibleRect: CGRect(origin: .zero, size: size),
            ),
            budget: DocumentController.budget,
        )
    }
}

/// Embeds a ``MarkdownTextView``. The view stays the same if the document or a modifier changes.
@MainActor
private struct HostedTextView {
    // MARK: - Public Properties
    let document: MarkdownDocument
    let animatesChanges: Bool

    // MARK: - Methods
    func makeCoordinator() -> TextViewCoordinator {
        TextViewCoordinator()
    }

    private func makeView(context: Context) -> MarkdownTextView {
        let view = MarkdownTextView()
        context.coordinator.connect(to: view)
        // Text that is there from the beginning is not new.
        update(view, context: context, isAnimated: false)
        return view
    }

    private func update(_ view: MarkdownTextView, context: Context, isAnimated: Bool) {
        context.coordinator.update(
            view,
            document: document,
            isAnimated: isAnimated,
            environment: context.environment,
            transaction: context.transaction,
        )
    }
}

#if canImport(UIKit)
extension HostedTextView: UIViewRepresentable {
    func makeUIView(context: Context) -> MarkdownTextView {
        makeView(context: context)
    }

    func updateUIView(_ view: MarkdownTextView, context: Context) {
        update(view, context: context, isAnimated: animatesChanges)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView view: MarkdownTextView, context _: Context) -> CGSize? {
        view.sizeThatFits(proposal)
    }

    static func dismantleUIView(_ view: MarkdownTextView, coordinator: TextViewCoordinator) {
        coordinator.disconnect(from: view)
    }
}
#else
extension HostedTextView: NSViewRepresentable {
    func makeNSView(context: Context) -> MarkdownTextView {
        makeView(context: context)
    }

    func updateNSView(_ view: MarkdownTextView, context: Context) {
        update(view, context: context, isAnimated: animatesChanges)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView view: MarkdownTextView, context _: Context) -> CGSize? {
        view.sizeThatFits(proposal)
    }

    static func dismantleNSView(_ view: MarkdownTextView, coordinator: TextViewCoordinator) {
        coordinator.disconnect(from: view)
    }
}
#endif

extension MarkdownDocument {
    /// The length of ``text`` in UTF-16 code units, without counting them.
    var textLength: Int {
        segments.last.map { NSMaxRange($0.textRange) } ?? 0
    }
}
#endif
