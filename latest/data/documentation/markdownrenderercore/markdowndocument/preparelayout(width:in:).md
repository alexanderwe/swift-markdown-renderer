<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/prepareLayout(width:in:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV0aB0E13prepareLayout5width2iny0C10Foundation7CGFloatV_7SwiftUI17EnvironmentValuesVtYaF"
  },
  "title" : "prepareLayout(width:in:)"
}
-->

# prepareLayout(width:in:)

Lays out the document in the background, so that the main thread has nothing left to do when a view shows it.

```
@MainActor func prepareLayout(width: CGFloat, in environment: EnvironmentValues) async
```

## Parameters

`width`

The width that will be available for the view. Text has to be laid out again for another one.

`environment`

The environment of the view. The font, the text size and the modifiers of this library have to be the
same, so read it inside of the views to which these modifiers are applied.

## Discussion

A [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) lays out what is visible when it appears, which is fast enough for most messages. If
messages are long or a lot of them appear at once, prepare them before you add them to your model:

```swift
struct ConversationView: View {
    @Environment(\.self) private var environment
    @State private var messages: [MarkdownDocument] = []

    private func receive(_ text: String, width: CGFloat) async {
        let document = await MarkdownDocument.parse(text)
        await document.prepareLayout(width: width, in: environment)
        messages.append(document)
    }
}
```

The result is kept in memory for a while, but it is not guaranteed to be there when a view needs it. Preparing hundreds of
messages at once is therefore no use. Cancelling the task stops the work and keeps what is finished.

On watchOS, this function does nothing.