#if !os(watchOS)
import MarkdownCore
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
    /// The available width is proposed to the view, and it decides about its height. A view without a height of its own, such as a
    /// chart, needs a `frame(height:)`. Wrap views of UIKit or AppKit in a `UIViewRepresentable` or `NSViewRepresentable`.
    ///
    /// When people select text, the block can only be selected as a whole, and copying it gives the original text.
    ///
    /// Only the views near the visible area exist. A view keeps its state while the block is still being received, but loses it
    /// when it was far away for some time.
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
    public func removeBlockView<Content>(for type: MarkdownBlockType<Content>) {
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
