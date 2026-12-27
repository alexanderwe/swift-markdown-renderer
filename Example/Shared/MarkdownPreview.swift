import MarkdownRenderer
import SwiftUI

// PLACEHOLDER: The renderer does not exist yet. This is the only file that has to change once it does:
//
// 1. Return `MarkdownView` in the body of `MarkdownPreview` and report the first drawn content to the probe.
// 2. Set `PreviewRenderer.kind` to `real` and list the features that work.
// 3. Remove the modifiers at the end of this file that the library offers by then. They have the names and parameters of
//    the planned API, so the screens use the real ones without any change.

/// Shows Markdown on all screens of the app.
///
/// Until the renderer is ready, it shows the text of the document without any formatting.
struct MarkdownPreview: View {
    private enum Content {
        case source(String)
        case document(MarkdownDocument)
    }

    private let content: Content

    @Environment(\.previewProbe) private var probe

    init(_ source: String) {
        content = .source(source)
    }

    init(document: MarkdownDocument) {
        content = .document(document)
    }

    var body: some View {
        let text = text
        Group {
            if text.utf8.count < 50000 {
                Text(text)
            } else {
                // A single text of this size stays blank, because it is taller than the largest layer that can be drawn.
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(text.split(separator: "\n").enumerated()), id: \.offset) { _, line in
                        Text(line)
                    }
                }
            }
        }
        .onAppear { probe?.contentDidAppear() }
    }

    private var text: String {
        switch content {
        case let .source(source): MarkdownDocument(parsing: source).text
        case let .document(document): document.text
        }
    }
}

/// Describes what is behind ``MarkdownPreview``. The app shows it and writes it into every performance report.
enum PreviewRenderer {
    enum Kind: String {
        case placeholder
        case real
    }

    static let kind = Kind.placeholder

    /// The features that work. The screens of all others explain that they are not available yet.
    static let availableFeatures: Set<PreviewFeature> = []

    /// How often a layout was reused, or `nil` as long as there is no cache.
    @MainActor static var cacheStatistics: CacheStatistics? { nil }
}

// MARK: - Planned modifiers
extension View {
    func markdownSelection(_: Binding<NSRange?>) -> some View { self }
    func markdownTheme(_: MarkdownTheme) -> some View { self }
    func markdownTableStyle(_: some MarkdownTableStyle) -> some View { self }
    func markdownTableLayout(_: MarkdownTableLayout) -> some View { self }
    func markdownImageLoader(_: some MarkdownImageLoader) -> some View { self }
}
