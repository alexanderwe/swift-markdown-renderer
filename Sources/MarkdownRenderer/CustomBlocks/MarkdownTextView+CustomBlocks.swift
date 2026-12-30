#if !os(watchOS)
import MarkdownRendererCore
public import SwiftUI

extension MarkdownTextView {
    /// Shows certain blocks with a view of its own.
    ///
    /// Use it for blocks that are more than text, such as diagrams:
    ///
    /// ```swift
    /// textView.setBlockView(for: .codeBlock(language: "mermaid")) { block in
    ///     DiagramView(source: block.content.code)
    /// }
    /// ```
    ///
    /// Your view gets the available width and decides its own height. If it has no height of its own, like a chart, add a
    /// `frame(height:)`. To use a view of UIKit or AppKit, wrap it in a `UIViewRepresentable` or `NSViewRepresentable`.
    ///
    /// Users can only select the block as a whole, and copying it gives them the original text.
    ///
    /// Only views near the visible area exist. Your view keeps its state while its block is still streaming, but loses it after
    /// being far away for some time.
    ///
    /// - Parameters:
    ///   - type: The blocks to replace. A previous view for the same type is not used anymore.
    ///   - content: Creates the view for a block. It is called again whenever the block changes.
    public func setBlockView<Content>(
        for type: MarkdownBlockType<Content>,
        @ViewBuilder content: @escaping @MainActor (MarkdownCustomBlock<Content>) -> some View,
    ) {
        var views = controller.customBlocks.views
        views.set(type, to: content)
        useBlockViews(views)
    }

    /// Shows certain blocks as text again.
    public func removeBlockView(for type: MarkdownBlockType<some Any>) {
        var views = controller.customBlocks.views
        views.remove(type.kind)
        useBlockViews(views)
    }

    /// - Parameter environment: The environment for the views, or `nil` if they inherit the one of this view.
    func useBlockViews(_ views: CustomBlockViews, environment: EnvironmentValues? = nil) {
        controller.use(views, environment: environment)
        if controller.needsLayout { documentOrStyleDidChange() }
    }
}
#endif
