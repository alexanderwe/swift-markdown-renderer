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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownImageLoader(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE19markdownImageLoaderyQrAD0dgH0_pSgF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownImageLoader(_:)"
}
-->

# markdownImageLoader(_:)

Sets the object that provides the images for [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownImageLoader(_ loader: (any MarkdownImageLoader)?) -> some View
```

## Parameters

`loader`

The loader, or `nil` to show the alternative text instead of images. Turn images off for text you
do not trust, such as the output of a language model. An image can otherwise send data from the conversation to a
server as part of its URL.

## Discussion

Without this modifier, a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) downloads images through secure connections.