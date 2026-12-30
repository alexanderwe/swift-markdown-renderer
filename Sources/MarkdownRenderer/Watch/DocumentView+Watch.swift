#if os(watchOS)
import MarkdownRendererCore
import SwiftUI

/// Shows a document. New text is there at once, because there are no streaming animations on watchOS.
struct DocumentView: View {
    // MARK: - Public Properties
    let document: MarkdownDocument
    let animatesChanges: Bool

    // MARK: - Subviews
    var body: some View {
        StackedDocument(document: document)
    }
}
#endif
