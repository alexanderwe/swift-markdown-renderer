<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/SwiftUICore/View/markdownStreamingAnimation(_:)-689bz",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE26markdownStreamingAnimationyQrqd__AD0dgH0Rd__lF"
  },
  "title" : "markdownStreamingAnimation(_:)"
}
-->

# markdownStreamingAnimation(_:)

Sets how text appears that is appended to a [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) within this view.

```
nonisolated func markdownStreamingAnimation(_ animation: some MarkdownStreamingAnimation) -> some View
```

## Discussion

By default, new text is there at once. On watchOS this is always the case.

```swift
MarkdownView(message.text, isComplete: message.isComplete)
    .markdownStreamingAnimation(.fade)
```