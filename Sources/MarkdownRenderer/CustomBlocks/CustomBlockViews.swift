import MarkdownRendererCore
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
    /// Shows certain blocks of ``MarkdownView``s within this view with a view of your own.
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
    /// Your view gets the available width and decides its own height. If it has no height of its own, like a chart, add a
    /// `frame(height:)`. It inherits the environment of the ``MarkdownView``, except for your custom block views, and handles
    /// touches, keyboard focus and accessibility itself. Users can only select the block as a whole, and copying it gives them
    /// the original text.
    ///
    /// Only views near the visible area exist. Your view keeps its state while its block is still streaming, but loses it after
    /// being far away for some time.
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
