<!--
{
  "documentType" : "article",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/SwiftMarkdownRenderer/ShowingConversations",
  "metadataVersion" : "0.1.0",
  "role" : "article",
  "title" : "Showing conversations"
}
-->

# Showing conversations

Keep a chat smooth, with thousands of messages and an answer that is still being written.

## Overview

A message is laid out in small parts, one for each paragraph, list item, table row and piece of code. Layouts are created away from the main thread and shared by all views, and a view only draws what is near the visible area. You get the best results if your app helps with two things.

### Parse messages before they are shown

Parsing is fast, but a message that scrolls into view should not have to wait for it. Keep a [`MarkdownDocument`](/documentation/MarkdownCore/MarkdownDocument) instead of the source:

```swift
struct Message: Identifiable {
    let id: UUID
    let document: MarkdownDocument
}

func message(from text: String) async -> Message {
    await Message(id: UUID(), document: MarkdownDocument.parse(text))
}
```

If your messages are long, you can also lay them out ahead with `prepareLayout(width:in:)`. Then only drawing is left when they appear.

### Put messages into a lazy stack

```swift
struct ConversationView: View {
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

A single long document needs no lazy stack. A `ScrollView` around the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) is enough.

### Append text while it arrives

If you receive single pieces, append them to a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream). Only the end of the document is parsed and laid out again, and markup without an end, such as `**bold`, is shown as if it were closed:

```swift
struct AnswerView: View {
    let tokens: AsyncStream<String>
    @State private var stream = MarkdownStream()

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

If you receive the whole text every time, pass it on and say whether it is complete. The view finds out what is new:

```swift
struct GrowingMessageView: View {
    let text: String
    let isComplete: Bool

    var body: some View {
        MarkdownView(text, isComplete: isComplete)
    }
}
```

### Create an animation for new text

New text can appear with [`fade`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation/fade), [`rise`](/documentation/MarkdownRenderer/MarkdownStreamingAnimation/rise) or your own animation. An animation only changes how text is drawn, so scrolling, the selection and VoiceOver do not depend on it. If somebody prefers reduced motion, only the opacity is used.

```swift
struct GrowAnimation: MarkdownStreamingAnimation {
    let duration = 0.25

    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let progress = configuration.progress
        return MarkdownStreamingAppearance(opacity: progress, scale: 0.8 + 0.2 * progress)
    }
}
```

The progress is linear. Use `UnitCurve` for another timing, or `Spring` for text that grows a little too large and then settles:

```swift
struct BounceAnimation: MarkdownStreamingAnimation {
    private let spring = Spring.bouncy(duration: 0.35, extraBounce: 0.1)

    var duration: TimeInterval {
        spring.settlingDuration(target: 1.0, epsilon: 0.01)
    }

    func appearance(configuration: Configuration) -> MarkdownStreamingAppearance {
        let value = spring.value(target: 1.0, time: configuration.progress * duration)
        return MarkdownStreamingAppearance(opacity: min(value, 1), scale: 0.6 + 0.4 * value)
    }
}
```

New text is drawn again for every frame until the `duration` is over. A spring needs a long time to rest completely, so the example uses a larger `epsilon` to stop as soon as the rest of the movement is too small to notice.