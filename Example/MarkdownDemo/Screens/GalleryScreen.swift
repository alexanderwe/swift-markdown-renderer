import MarkdownRenderer
import SwiftUI

/// Shows every Markdown feature on its own page, and the longer test documents.
struct GalleryScreen: View {
    var body: some View {
        List {
            Section("Features") {
                ForEach(GalleryPage.allCases) { page in
                    NavigationLink(value: page) {
                        Label(page.title, systemImage: page.systemImage)
                    }
                    .accessibilityIdentifier("page-\(page.rawValue)")
                }
            }
            Section("Test Documents") {
                ForEach(TestDocument.allCases) { document in
                    NavigationLink(value: document) {
                        Label(document.title, systemImage: "doc.text")
                    }
                    .accessibilityIdentifier("document-\(document.rawValue)")
                }
            }
        }
        #if os(tvOS)
        .labelReservedIconWidth(60) // Otherwise wide symbols touch the title.
        #endif
        .navigationTitle("Gallery")
        .navigationDestination(for: GalleryPage.self) { page in
            DocumentPage(title: page.title, source: page.source)
        }
        .navigationDestination(for: TestDocument.self) { document in
            DocumentPage(title: document.title, source: document.source)
        }
    }
}

/// Shows a document either rendered or as source.
struct DocumentPage: View {
    private enum Mode: String, CaseIterable {
        case rendered = "Rendered"
        case source = "Source"
    }

    // MARK: - State Properties
    @State private var mode = Mode.rendered

    // MARK: - Public Properties
    let title: String
    let source: String

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            Group {
                switch mode {
                case .rendered:
                    // These texts belong to the app, so their images can come from any server.
                    MarkdownView(source)
                        .markdownImageLoader(.remote)
                case .source:
                    Text(source)
                        .font(.callout.monospaced())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        #if !os(tvOS)
                        .textSelection(.enabled)
                        #endif
                }
            }
            .padding()
            .readableWidth()
        }
        .navigationTitle(title)
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            .withoutToolbarBackground()
        }
    }
}

#Preview {
    NavigationStack { GalleryScreen() }
}
