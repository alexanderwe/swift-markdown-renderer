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

Mark ranges of text and scroll to them, for example to build a search.

## Overview

A [`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight) gives a range of text a background. Use it to mark search results, quotes or comments. The library doesn’t search the text itself, so you decide which ranges to highlight.

Ranges count UTF-16 code units in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text). This is the text on screen and not the Markdown source, so if you search it for `bold`, you also find `**bo**ld`.

```swift
MarkdownView(document)
    .markdownHighlights(matches.map { match in
        MarkdownHighlight(match, appearance: match == currentMatch ? .prominent : .automatic)
    })
    .markdownScrollTarget($scrollTarget)
```

In UIKit and AppKit, use the same features of [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView):

```swift
textView.highlights = matches.map { MarkdownHighlight($0) }
textView.scrollRangeToVisible(matches[0])
```

Highlights don’t change the layout, and the text stays selectable. They also stay in place when more text arrives. When you switch to a different document, remove or replace them.

### Move smoothly to a match

By default, the text jumps to the range. That’s right while someone is still typing, but when they go from one match to the next, a movement is easier to follow. Set the scroll target within `withAnimation(_:_:)`:

```swift
Button("Next Match") {
    withAnimation { scrollTarget = nextMatch }
}
```

In UIKit and AppKit, pass `true` for `animated`:

```swift
textView.scrollRangeToVisible(nextMatch, animated: true)
```

The animation always takes the same short time, even to a match at the other end of a long document, and whichever animation you pass to `withAnimation(_:_:)`. It stops when someone scrolls. If they’ve turned on *Reduce Motion*, the text still jumps.

### Choose a color and a shape

[`automatic`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance/automatic) is a yellow marker that adapts to light and dark mode. Use [`prominent`](/documentation/MarkdownRenderer/MarkdownHighlightAppearance/prominent) for a highlight that should stand out from the others, such as the current match.

For anything else, choose your own colors and any SwiftUI `Shape`, which also works in UIKit and AppKit. Each line of the text gets its own shape:

```swift
let quote = MarkdownHighlightAppearance(background: .green.opacity(0.3), shape: .capsule)
let comment = MarkdownHighlightAppearance(background: .orange, shape: Underline())

struct Underline: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX, y: rect.maxY - 2, width: rect.width, height: 2))
    }
}
```

If you don’t set a text color, the text keeps its own colors, such as those of links and code. Set one if they would be hard to read on your background.

### Find text in a chat

A chat shows its messages in a lazy stack or a list, where a row only exists near the visible area. Scroll to the row until it exists, and then to the text inside it:

```swift
struct ChatView: View {
    struct Match: Equatable {
        let messageID: Message.ID
        let range: NSRange
    }

    /// Changes while scrolling, which must not update the view.
    final class ExistingRows {
        var ids: Set<Message.ID> = []
    }

    @State private var scrollTarget: Match?
    @State private var existingRows = ExistingRows()

    let messages: [Message]
    let currentMatch: Match?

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

To animate this as well, call `scrollTo(_:)` and set `scrollTarget` within `withAnimation(_:_:)`.

> Important: Call `scrollTo(_:)` without an anchor, and don’t use a `ScrollPosition`. Otherwise, SwiftUI keeps returning to the edge of the row on iOS instead of staying at the text.

If your chat mixes very short messages with messages that are many screens high, a `LazyVStack` can fail to reach a row that is far away. Use a `List` to avoid this. On tvOS, the text can also move out of view again if a message is more than a hundred screens high.

### Use the system find bar

On iOS, iPadOS and visionOS, add a `UIFindInteraction` to show the find bar. It asks your `UIFindSession` for the matches, and the session highlights them:

```swift
final class TextFindSession: UIFindSession {
    override var resultCount: Int { matches.count }
    override var highlightedResultIndex: Int { currentIndex ?? NSNotFound }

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
        // The first match should be there at once, while someone is still typing.
        let isFirst = currentIndex == nil
        currentIndex = (index + matches.count) % matches.count
        showMatches()
        if let currentIndex { textView?.scrollRangeToVisible(matches[currentIndex], animated: !isFirst) }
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
        // Without this, the find bar does not show how many matches there are.
        interaction?.updateResultCount()
    }
}
```

Return the session from `findInteraction(_:sessionFor:)`, and remove the highlights in `findInteraction(_:didEnd:)`. The sample app also shows how to support the keyboard shortcuts.

On macOS, you don’t need any of this. If your [`MarkdownTextView`](/documentation/MarkdownRenderer/MarkdownTextView) is the document view of an `NSScrollView`, it already has the find bar, and AppKit draws the matches.