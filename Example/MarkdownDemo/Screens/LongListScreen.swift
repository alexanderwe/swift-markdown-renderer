import MarkdownRenderer
import SwiftUI

/// Shows a single document that consists of one very long list.
struct LongListScreen: View {
    // MARK: - State Properties
    @State private var itemCount = 1000
    @State private var document: MarkdownDocument?
    @State private var position = ScrollPosition(edge: .top)

    // MARK: - Subviews
    var body: some View {
        ScrollView {
            if let document {
                MarkdownView(document)
                    .padding()
                    .readableWidth()
            }
        }
        .scrollPosition($position)
        .overlay {
            if document == nil {
                ProgressView("Preparing \(itemCount) items…")
            }
        }
        .navigationTitle("Long List")
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Scroll to Top", systemImage: "arrow.up.to.line") {
                    withAnimation { position.scrollTo(edge: .top) }
                }
                Button("Scroll to Bottom", systemImage: "arrow.down.to.line") {
                    withAnimation { position.scrollTo(edge: .bottom) }
                }
                Picker("Items", selection: $itemCount) {
                    ForEach([100, 1000, 10000], id: \.self) { Text("\($0) items") }
                }
                .pickerStyle(.menu)
            }
        }
        .task(id: itemCount) {
            document = nil
            var generator = DocumentGenerator()
            document = await MarkdownDocument.parse(generator.longList(itemCount: itemCount))
        }
    }
}

#Preview {
    NavigationStack { LongListScreen() }
}
