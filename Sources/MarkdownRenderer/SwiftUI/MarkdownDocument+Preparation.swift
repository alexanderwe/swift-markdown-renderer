public import CoreGraphics
public import MarkdownRendererCore
public import SwiftUI

@MainActor
extension MarkdownDocument {
    /// Lays out the document in the background, so that a view can show it without any work on the main thread for that.
    ///
    /// A ``MarkdownRenderer/MarkdownView`` lays out what is visible when it appears, which is fast enough for most messages. If
    /// messages are long or a lot of them appear at once, prepare them before you add them to your model:
    ///
    /// ```swift
    /// struct ConversationView: View {
    ///     @Environment(\.self) private var environment
    ///     @State private var messages: [MarkdownDocument] = []
    ///
    ///     private func receive(_ text: String, width: CGFloat) async {
    ///         let document = await MarkdownDocument.parse(text)
    ///         await document.prepareLayout(width: width, in: environment)
    ///         messages.append(document)
    ///     }
    /// }
    /// ```
    ///
    /// The result is kept in memory for a while, but it is not guaranteed to be there when a view needs it. Preparing hundreds of
    /// messages at once is therefore no use. Cancelling the task stops the work and keeps what is finished.
    ///
    /// On watchOS, this function does nothing.
    ///
    /// - Parameters:
    ///   - width: The width that will be available for the view. Text has to be laid out again for another one.
    ///   - environment: The environment of the view. The font, the text size and the modifiers of this library have to be the
    ///     same, so read it inside of the views to which these modifiers are applied.
    public func prepareLayout(width: CGFloat, in environment: EnvironmentValues) async {
        #if !os(watchOS)
        await prepareLayout(width: width, in: environment, engine: .shared)
        #endif
    }

    #if !os(watchOS)
    func prepareLayout(width: CGFloat, in environment: EnvironmentValues, engine: LayoutEngine) async {
        let controller = DocumentController(
            document: self,
            style: RenderStyle(environment),
            engine: engine,
            mathRenderer: environment.markdownMathRenderer.value(standard: StandardMathRenderer.shared),
            syntaxHighlighter: environment.markdownSyntaxHighlighter.value(standard: StandardSyntaxHighlighter.shared),
        )
        controller.imageLoader = environment.markdownImageLoader.value(standard: MarkdownRemoteImageLoader())
        controller.displayScale = environment.displayScale
        controller.use(environment.markdownBlockViews, environment: environment)
        await controller.prepareLayout(width: width)
    }
    #endif
}

#if !os(watchOS)
extension MarkdownTextView {
    /// Lays out another document in the background with the settings of this view, so that a view with the same settings can show
    /// it without any work on the main thread for that.
    ///
    /// Use this if you know which messages will appear soon, for example in `collectionView(_:prefetchItemsAt:)`. The view itself
    /// does not change and does not have to be visible:
    ///
    /// ```swift
    /// await prototype.prepareLayout(for: document, width: 320)
    /// ```
    ///
    /// The result is kept in memory for a while, but it is not guaranteed to be there when a view needs it. Cancelling the task
    /// stops the work and keeps what is finished.
    ///
    /// - Parameters:
    ///   - document: The document that will be shown.
    ///   - width: The width that will be available for the view. Text has to be laid out again for another one.
    public func prepareLayout(for document: MarkdownDocument, width: CGFloat) async {
        let controller = DocumentController(
            document: document,
            style: controller.style,
            mathRenderer: mathRenderer,
            syntaxHighlighter: syntaxHighlighter,
        )
        controller.imageLoader = imageLoader
        controller.displayScale = self.controller.displayScale
        controller.use(self.controller.customBlocks.views)
        await controller.prepareLayout(width: width)
    }
}
#endif
