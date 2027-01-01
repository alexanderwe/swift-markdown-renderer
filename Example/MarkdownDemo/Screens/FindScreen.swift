#if !os(tvOS)
import MarkdownRenderer
import SwiftUI

/// Finds text in a conversation, even in messages that are not on screen.
///
/// The library shows the highlights and scrolls to them. What to look for and how it looks is up to the app.
struct FindScreen: View {
    private struct Match: Equatable {
        let messageID: ChatMessage.ID
        let range: NSRange
    }

    private struct Request: Equatable {
        /// Somebody can ask for the same match again.
        var count = 0
        /// While somebody types, the text should be there at once. From one match to the next, a movement is easier to follow.
        var isAnimated = false
    }

    /// The rows of the lazy stack that exist. They change while scrolling, which must not update the screen.
    private final class ExistingRows {
        var ids: Set<ChatMessage.ID> = []
    }

    // MARK: - State Properties
    @State private var messages = ChatMessage.samples()
    @State private var query = LaunchArguments.value(of: "-query") ?? ""
    @State private var matches: [Match] = []
    @State private var currentIndex = 0
    /// The last request to show the current match.
    @State private var request = Request()
    /// The match to scroll to, as soon as its message exists.
    @State private var scrollTarget: Match?
    @State private var existingRows = ExistingRows()
    @State private var color = HighlightColor.yellow
    @State private var shape = HighlightShape.rounded
    @FocusState private var isSearching: Bool

    // MARK: - Private Properties
    private var currentMatch: Match? {
        matches.indices.contains(currentIndex) ? matches[currentIndex] : nil
    }

    // MARK: - Subviews
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 20) {
                    ForEach(messages) { message in
                        MessageRow(message)
                            .markdownHighlights(highlights(in: message))
                            .markdownScrollTarget(scrollTarget(in: message))
                            .onAppear { existingRows.ids.insert(message.id) }
                            .onDisappear { existingRows.ids.remove(message.id) }
                    }
                }
                .padding()
                .readableWidth()
            }
            .task(id: request) { await showCurrentMatch(with: proxy) }
        }
        .safeAreaBar(edge: .bottom) { findBar }
        .navigationTitle("Find")
        #if !os(macOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Highlight", systemImage: "highlighter") {
                    Picker("Color", selection: $color) {
                        ForEach(HighlightColor.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    Picker("Shape", selection: $shape) {
                        ForEach(HighlightShape.allCases, id: \.self) { Text($0.rawValue) }
                    }
                }
            }
        }
        .onChange(of: query, initial: true) { find() }
    }

    // MARK: Find bar
    private var findBar: some View {
        HStack(spacing: 4) {
            Button { isSearching = true } label: { icon("Find", "magnifyingglass") }
                .keyboardShortcut("f", modifiers: .command)
            TextField("Find in Conversation", text: $query)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .padding(.vertical, 8)
                .focused($isSearching)
                .accessibilityIdentifier("find-field")
                .onSubmit { move(by: 1) }
            if !query.isEmpty {
                Text(matches.isEmpty ? "No results" : "\(currentIndex + 1) of \(matches.count)")
                    .monospacedDigit()
                    .fixedSize()
                    .accessibilityIdentifier("match-count")
            }
            Group {
                Button { move(by: -1) } label: { icon("Previous Match", "chevron.up") }
                    .keyboardShortcut("g", modifiers: [.command, .shift])
                Button { move(by: 1) } label: { icon("Next Match", "chevron.down") }
                    .keyboardShortcut("g", modifiers: .command)
            }
            .disabled(matches.isEmpty)
        }
        .buttonStyle(.borderless)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        #if os(visionOS)
        .glassBackgroundEffect(in: .capsule)
        #else
        // Glass would be too transparent for a text field above other text.
        .background(.regularMaterial, in: .capsule)
        #endif
        .frame(maxWidth: 600)
        .padding()
    }

    /// A symbol that is large enough to be touched.
    private func icon(_ title: String, _ systemImage: String) -> some View {
        #if os(macOS)
        let length: CGFloat = 28
        #else
        let length: CGFloat = 44
        #endif
        return Label(title, systemImage: systemImage)
            .labelStyle(.iconOnly)
            .frame(width: length, height: length)
            .contentShape(.rect)
    }

    // MARK: - Methods

    // MARK: Finding
    private func find() {
        matches = messages.flatMap { message in
            message.document.text.ranges(of: query).map { Match(messageID: message.id, range: $0) }
        }
        currentIndex = 0
        request = Request(count: request.count + 1)
    }

    /// Shows the next or the previous match, and starts again after the last one.
    private func move(by offset: Int) {
        guard !matches.isEmpty else { return }
        currentIndex = (currentIndex + offset + matches.count) % matches.count
        request = Request(count: request.count + 1, isAnimated: true)
    }

    private func highlights(in message: ChatMessage) -> [MarkdownHighlight] {
        let current = currentMatch
        return matches.filter { $0.messageID == message.id }.map { match in
            MarkdownHighlight(match.range, appearance: shape.appearance(color, isCurrent: match == current))
        }
    }

    // MARK: Scrolling
    /// The row of a message far away does not exist. It has to appear before its text can scroll to a match.
    private func showCurrentMatch(with proxy: ScrollViewProxy) async {
        scrollTarget = nil
        guard let match = currentMatch else { return }
        let animation: Animation? = request.isAnimated ? .easeInOut(duration: 0.3) : nil
        while !existingRows.ids.contains(match.messageID), !Task.isCancelled {
            // With an anchor, SwiftUI would keep returning to the edge of the message.
            withAnimation(animation) { proxy.scrollTo(match.messageID) }
            try? await Task.sleep(for: .milliseconds(50))
        }
        if !Task.isCancelled { withAnimation(animation) { scrollTarget = match } }
    }

    private func scrollTarget(in message: ChatMessage) -> Binding<NSRange?> {
        Binding {
            scrollTarget?.messageID == message.id ? scrollTarget?.range : nil
        } set: { range in
            if range == nil { scrollTarget = nil }
        }
    }
}

#Preview {
    NavigationStack { FindScreen() }
}
#endif
