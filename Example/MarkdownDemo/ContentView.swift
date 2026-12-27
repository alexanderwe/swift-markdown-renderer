import SwiftUI

/// Shows the list of all screens and the selected one.
struct ContentView: View {
    /// Nothing is selected at first on an iPhone. Otherwise it would open a screen instead of the list.
    @State private var selection: Screen?

    init(initialScreen: Screen?) {
        #if os(macOS) || os(tvOS)
        _selection = State(initialValue: initialScreen ?? .gallery)
        #else
        _selection = State(initialValue: initialScreen)
        #endif
    }

    #if os(tvOS)
    var body: some View {
        TabView(selection: $selection) {
            ForEach(Screen.features + [.performance]) { screen in
                Tab(screen.title, systemImage: screen.systemImage, value: screen) {
                    NavigationStack { screen.content }
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
    }
    #else
    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Section("Features") {
                    ForEach(Screen.features, content: row)
                }
                Section("Measurements") {
                    row(for: .performance)
                }
            }
            .navigationTitle("Markdown")
            #if os(macOS)
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
            #endif
        } detail: {
            // Larger devices show the detail next to the list, even if nothing is selected yet.
            let screen = selection ?? .gallery
            NavigationStack { screen.content }
                // Every screen starts with its own navigation path.
                .id(screen)
        }
    }

    private func row(for screen: Screen) -> some View {
        NavigationLink(value: screen) {
            Label(screen.title, systemImage: screen.systemImage)
        }
        .accessibilityIdentifier("screen-\(screen.rawValue)")
    }
    #endif
}

#Preview {
    ContentView(initialScreen: nil)
}
