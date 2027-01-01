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
  "identifier" : "/documentation/MarkdownRenderer/SwiftUICore/View/markdownImageLoader(_:)-6h83g",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE19markdownImageLoaderyQrqd__AD0dgH0Rd__lF"
  },
  "title" : "markdownImageLoader(_:)"
}
-->

# markdownImageLoader(_:)

Turns on the images of [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view, and sets where they come from.

```
nonisolated func markdownImageLoader(_ loader: some MarkdownImageLoader) -> some View
```

## Discussion

Without this modifier, you see the alternative text of an image instead. Choose [`remote`](/documentation/MarkdownRenderer/MarkdownImageLoader/remote) to
load images from the internet too, or [`embedded`](/documentation/MarkdownRenderer/MarkdownImageLoader/embedded) to only show those that are a part of the text:

```swift
MarkdownView(article)
    .markdownImageLoader(.remote)
```

> Important: An image from the internet is loaded as soon as it is visible, and nobody has to click on anything. Its URL
> can contain data, such as a part of a conversation that a language model was tricked into writing there. Prefer
> ``doc://dev.alexanderweiss.swift_markdown_renderer/documentation/MarkdownRenderer/MarkdownImageLoader/embedded`` for text you do not trust, or a loader of your own that only accepts certain servers.