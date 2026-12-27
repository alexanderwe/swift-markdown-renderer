import SwiftUI

/// Uses the renderer together with UIKit or AppKit.
struct PlatformViewsScreen: View {
    private enum Example: String, CaseIterable {
        case hosted = "In a Table View"
        case native = "MarkdownTextView"
    }

    @State private var example = Example.hosted

    var body: some View {
        Group {
            switch example {
            case .hosted:
                MessageTable(messages: ChatMessage.samples())
                    .ignoresSafeArea(edges: .bottom)
            case .native:
                ContentUnavailableView(
                    "Not Available Yet",
                    systemImage: "hammer",
                    description: Text(
                        "MarkdownTextView, the \(Screen.platformViews.title) view of the library, does not exist yet.",
                    ),
                )
            }
        }
        .rendererNotice(for: example == .hosted ? .formatting : .platformView)
        .navigationTitle(Screen.platformViews.title)
        #if !os(macOS) && !os(tvOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Picker("Example", selection: $example) {
                    ForEach(Example.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }
    }
}

#Preview {
    NavigationStack { PlatformViewsScreen() }
}
