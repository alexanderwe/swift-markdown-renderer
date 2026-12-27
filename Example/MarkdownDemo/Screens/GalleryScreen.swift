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
            DocumentPage(title: page.title, source: page.source, plannedFeatures: page.plannedFeatures)
        }
        .navigationDestination(for: TestDocument.self) { document in
            DocumentPage(title: document.title, source: document.source, plannedFeatures: PlannedFeature.allCases)
        }
    }
}

/// Shows a document either rendered or as source.
struct DocumentPage: View {
    private enum Mode: String, CaseIterable {
        case rendered = "Rendered"
        case source = "Source"
    }

    let title: String
    let source: String
    let plannedFeatures: [PlannedFeature]

    @State private var mode = Mode.rendered

    var body: some View {
        ScrollView {
            Group {
                switch mode {
                case .rendered:
                    MarkdownView(source)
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
        .notice(for: plannedFeatures)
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
        }
    }
}

#Preview {
    NavigationStack { GalleryScreen() }
}
