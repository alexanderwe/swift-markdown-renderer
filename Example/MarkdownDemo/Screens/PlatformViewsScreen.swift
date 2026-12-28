import SwiftUI

/// Uses the renderer together with UIKit or AppKit.
struct PlatformViewsScreen: View {
    private enum Example: String, CaseIterable {
        case hosted = "Table View"
        case native = "Text View"
    }

    @State private var example = Example.hosted

    var body: some View {
        Group {
            switch example {
            case .hosted:
                MessageTable(messages: ChatMessage.samples())
                    .ignoresSafeArea(edges: .bottom)
            case .native:
                TextViewExample()
                    .ignoresSafeArea(edges: .bottom)
            }
        }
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
            .withoutToolbarBackground()
        }
    }
}

#Preview {
    NavigationStack { PlatformViewsScreen() }
}
