<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ShowingConversations",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Showing chats and streaming answers"
}
-->

# Showing chats and streaming answers

Build a chat that scrolls smoothly through thousands of messages, and show an answer from a language model while it’s still arriving.

## Overview

A chat is demanding in two ways: it contains many messages, and the newest one can grow with every word. This guide covers both. If your app only shows a single text that arrives in pieces, such as a generated summary, go straight to [Append text while it arrives](#Append-text-while-it-arrives).

The library lays out a message in small parts: one for each paragraph and list item, and for every few table rows or lines of code. It creates these layouts off the main thread, shares them between all views, and only draws what is near the visible area. To get the best performance, parse your messages before you show them and put them into a lazy stack.

### Parse messages before you show them

Parsing is fast, but a message shouldn’t have to wait for it while it scrolls into view. Parse each message with [`parse(_:options:)`](/documentation/MarkdownRendererCore/MarkdownDocument/parse(_:options:)) and store the [`MarkdownDocument`](/documentation/MarkdownRendererCore/MarkdownDocument) instead of the source:

```swift
struct Message: Identifiable {
    let id: UUID
    let document: MarkdownDocument
}

func message(from text: String) async -> Message {
    await Message(id: UUID(), document: MarkdownDocument.parse(text))
}
```

If your messages are long, you can also create their layout in advance with [`prepareLayout(width:in:)`](/documentation/MarkdownRendererCore/MarkdownDocument/prepareLayout(width:in:)). They then only have to be drawn when they appear.

### Put messages into a lazy stack

A `LazyVStack` only creates the messages near the visible area:

```swift
struct ChatView: View {
    let messages: [Message]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                ForEach(messages) { message in
                    MarkdownView(message.document)
                }
            }
        }
        .defaultScrollAnchor(.bottom)
    }
}
```

For a single long document, you don’t need a lazy stack. A `ScrollView` around the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) is enough.

### Append text while it arrives

If you receive text in pieces, add them to a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream) with [`append(_:)`](/documentation/MarkdownRenderer/MarkdownStream/append(_:)), and call [`finish()`](/documentation/MarkdownRenderer/MarkdownStream/finish()) at the end. Only the end of the document is parsed and laid out again. Unfinished markup such as `**bold` or `H<sub>2` is already shown as if it were closed:

```swift
struct AnswerView: View {
    @State private var stream = MarkdownStream()

    let tokens: AsyncStream<String>

    var body: some View {
        MarkdownView(stream)
            .markdownStreamingAnimation(.fade)
            .task {
                for await token in tokens {
                    stream.append(token)
                }
                stream.finish()
            }
    }
}
```

If you receive the whole text every time, pass it to [`init(_:isComplete:)`](/documentation/MarkdownRenderer/MarkdownView/init(_:isComplete:)) and tell the view whether the text is complete. The view finds out what is new:

```swift
struct GrowingMessageView: View {
    let text: String
    let isComplete: Bool

    var body: some View {
        MarkdownView(text, isComplete: isComplete)
    }
}
```

### Animate new text

Apply [`markdownStreamingAnimation(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownStreamingAnimation(_:)-689bz) to animate new text with [`fade`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation/fade), [`rise`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation/rise) or your own [`MarkdownStreamingAnimation`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation). An animation only changes how text is drawn, so it doesn’t affect scrolling, the selection or VoiceOver. If someone prefers reduced motion, only the opacity changes.

This animation lets new text grow into place:

```swift
struct GrowAnimation: MarkdownStreamingAnimation {
    let duration = 0.25

    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let progress = configuration.progress
        return MarkdownStreamingAppearance(opacity: progress, scale: 0.8 + 0.2 * progress)
    }
}
```

The progress is linear. Use `UnitCurve` for a different timing, or `Spring` to let the text grow slightly too large before it settles:

```swift
struct BounceAnimation: MarkdownStreamingAnimation {
    var duration: TimeInterval {
        spring.settlingDuration(target: 1.0, epsilon: 0.01)
    }

    private let spring = Spring.bouncy(duration: 0.35, extraBounce: 0.1)

    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let value = spring.value(target: 1.0, time: configuration.progress * duration)
        return MarkdownStreamingAppearance(opacity: min(value, 1), scale: 0.6 + 0.4 * value)
    }
}
```

New text is redrawn for every frame until the [`duration`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation/duration) is over. A spring needs a long time to come to rest, so this example uses a larger `epsilon` to stop as soon as the remaining movement is too small to notice.