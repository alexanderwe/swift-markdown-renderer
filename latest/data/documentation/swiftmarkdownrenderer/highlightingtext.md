<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/HighlightingText",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Highlighting and finding text"
}
-->

# Highlighting and finding text

Mark parts of a text, and take people to them.

## Overview

A [`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight) gives a range of the text a background. Use it for the matches of a search, for quotes or for comments. The library does not search itself, so the app decides what to look for.

Ranges count UTF-16 code units in [`text`](/documentation/MarkdownCore/MarkdownDocument/text). That is the text on screen and not the source, so a search for `bold` also finds `**bo**ld`.

```swift
MarkdownView(document)
    .markdownHighlights(matches.map { match in
        MarkdownHighlight(match, appearance: match == currentMatch ? .prominent : .automatic)
    })
    .markdownScrollTarget($scrollTarget)
```

In UIKit and AppKit, a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) has the same features:

```swift
textView.highlights = matches.map { MarkdownHighlight($0) }
textView.scrollRangeToVisible(matches[0])
```

Highlights do not change the layout, and people can still select the text. They stay when more text arrives. Remove or replace them together with a different document.

### Choose a color and a shape

[`automatic`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance/automatic) is a yellow marker that adapts to light and dark mode. [`prominent`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance/prominent) stands out between the others, for example as the current match.

For anything else, choose the colors and any `Shape` of SwiftUI, which also works in UIKit and AppKit. Every line of the text gets a shape of its own:

```swift
let quote = MarkdownHighlightAppearance(background: .green.opacity(0.3), shape: .capsule)
let comment = MarkdownHighlightAppearance(background: .orange, shape: Underline())

struct Underline: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.maxY - 2, width: rect.width, height: 2))
    }
}
```

Without a text color, the text keeps its own colors, such as those of links and code. Set one if the background is so strong that they would be hard to read.

### Find text in a conversation

A row of a lazy stack or a list only exists near the visible area. Scroll to the row until it exists, and to the text in it afterwards:

```swift
struct Conversation: View {
    struct Match: Equatable {
        let messageID: Message.ID
        let range: NSRange
    }

    /// Changes while scrolling, which must not update the view.
    final class ExistingRows {
        var ids: Set<Message.ID> = []
    }

    let messages: [Message]
    let currentMatch: Match?
    @State private var scrollTarget: Match?
    @State private var existingRows = ExistingRows()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack {
                    ForEach(messages) { message in
                        MarkdownView(message.document)
                            .markdownScrollTarget(scrollTarget(in: message))
                            .onAppear { existingRows.ids.insert(message.id) }
                            .onDisappear { existingRows.ids.remove(message.id) }
                    }
                }
            }
            .task(id: currentMatch) {
                scrollTarget = nil
                guard let match = currentMatch else { return }
                while !existingRows.ids.contains(match.messageID), !Task.isCancelled {
                    proxy.scrollTo(match.messageID)
                    try? await Task.sleep(for: .milliseconds(50))
                }
                if !Task.isCancelled { scrollTarget = match }
            }
        }
    }

    private func scrollTarget(in message: Message) -> Binding<NSRange?> {
        Binding {
            scrollTarget?.messageID == message.id ? scrollTarget?.range : nil
        } set: { range in
            if range == nil { scrollTarget = nil }
        }
    }
}
```

> Important: Call `scrollTo(_:)` without an anchor, and do not use a `ScrollPosition` for this. On iOS, SwiftUI then keeps returning to the edge of the row instead of staying at the text.

If a conversation contains messages that are many screens high next to very short ones, a `LazyVStack` can miss a row that is far away, whatever is in it. A `List` does not have this problem. On tvOS, the text can also move away again if a message is more than a hundred screens high.

### Use the find bar of the system

On iOS, iPadOS and visionOS, a `UIFindInteraction` shows the find bar and asks a `UIFindSession` for the matches. The session highlights them:

```swift
final class TextFindSession: UIFindSession {
    private weak var interaction: UIFindInteraction?
    private weak var textView: MarkdownTextView?
    private var matches: [NSRange] = []
    /// `nil` directly after a search. The find bar then asks for the next match, which is the first one.
    private var currentIndex: Int?

    init(textView: MarkdownTextView, interaction: UIFindInteraction) {
        self.textView = textView
        self.interaction = interaction
        super.init()
    }

    override var resultCount: Int { matches.count }
    override var highlightedResultIndex: Int { currentIndex ?? NSNotFound }

    override func performSearch(query: String, options: UITextSearchOptions?) {
        matches = []
        currentIndex = nil
        let text = (textView?.document.text ?? "") as NSString
        var rest = NSRange(location: 0, length: text.length)
        while !query.isEmpty, rest.length > 0 {
            let match = text.range(of: query, options: options?.stringCompareOptions ?? .caseInsensitive, range: rest)
            guard match.length > 0 else { break }
            matches.append(match)
            rest = NSRange(location: NSMaxRange(match), length: text.length - NSMaxRange(match))
        }
        showMatches()
    }

    override func highlightNextResult(in direction: UITextStorageDirection) {
        guard !matches.isEmpty else { return }
        let index = direction == .forward ? (currentIndex ?? -1) + 1 : (currentIndex ?? 0) - 1
        currentIndex = (index + matches.count) % matches.count
        showMatches()
    }

    override func invalidateFoundResults() {
        matches = []
        currentIndex = nil
        showMatches()
    }

    private func showMatches() {
        textView?.highlights = matches.enumerated().map { index, match in
            MarkdownHighlight(match, appearance: index == currentIndex ? .prominent : .automatic)
        }
        if let currentIndex { textView?.scrollRangeToVisible(matches[currentIndex]) }
        // Without this, the find bar does not show how many matches there are.
        interaction?.updateResultCount()
    }
}
```

Return the session from `findInteraction(_:sessionFor:)`, and remove the highlights in `findInteraction(_:didEnd:)`. The sample app also supports the keyboard shortcuts.

On macOS, a [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) that is the document view of an `NSScrollView` already has the find bar of the system, and AppKit draws the matches.