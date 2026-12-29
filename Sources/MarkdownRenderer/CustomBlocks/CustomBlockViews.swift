import MarkdownCore
public import SwiftUI

/// The views of the app and the blocks they are for.
struct CustomBlockViews {
    /// The view for a block, and the ``MarkdownCustomBlock`` it was created with.
    typealias BlockView = (block: AnyHashable, body: AnyView)

    // MARK: - Public Properties
    var isEmpty: Bool { views.isEmpty }
    var kinds: Set<CustomBlockKind> { Set(views.keys) }

    // MARK: - Private Properties
    private var views: [CustomBlockKind: @MainActor (CustomBlock, MarkdownDocument) -> BlockView?] = [:]

    // MARK: - Methods
    mutating func set<Content>(
        _ type: MarkdownBlockType<Content>,
        to view: @escaping @MainActor (MarkdownCustomBlock<Content>) -> some View,
    ) {
        views[type.kind] = { block, document in document.content(of: block, as: type).map { ($0, AnyView(view($0))) } }
    }

    mutating func remove(_ kind: CustomBlockKind) {
        views[kind] = nil
    }

    @MainActor
    func view(for block: CustomBlock, in document: MarkdownDocument) -> BlockView? {
        views[block.kind]?(block, document)
    }
}

extension EnvironmentValues {
    @Entry var markdownBlockViews = CustomBlockViews()
}

extension View {
    /// Shows certain blocks of ``MarkdownView``s within this view with a view of its own.
    ///
    /// Use it for blocks that are more than text, such as diagrams:
    ///
    /// ```swift
    /// MarkdownView(message.text, isComplete: message.isComplete)
    ///     .markdownBlockView(for: .codeBlock(language: "mermaid")) { block in
    ///         if block.isComplete {
    ///             DiagramView(source: block.content.code)
    ///         } else {
    ///             ProgressView()
    ///         }
    ///     }
    /// ```
    ///
    /// The available width is proposed to the view, and it decides about its height. A view without a height of its own, such
    /// as a chart, needs a `frame(height:)`. It inherits the environment of the ``MarkdownView`` and handles touches, the
    /// keyboard focus and accessibility itself. Another ``MarkdownView`` inside of it shows all blocks as usual. When people
    /// select text, the block can only be selected as a whole, and copying it gives the original text.
    ///
    /// Only the views near the visible area exist. A view keeps its state while the block is still being received, but loses it
    /// when it was far away for some time.
    ///
    /// Apply the modifier several times for different blocks. The innermost one wins if there are several for the same type.
    ///
    /// - Parameters:
    ///   - type: The blocks to replace.
    ///   - content: Creates the view for a block. It is called again whenever the block changes.
    public nonisolated func markdownBlockView<Content>(
        for type: MarkdownBlockType<Content>,
        @ViewBuilder content: @escaping @MainActor (MarkdownCustomBlock<Content>) -> some View,
    ) -> some View {
        transformEnvironment(\.markdownBlockViews) { $0.set(type, to: content) }
    }
}
