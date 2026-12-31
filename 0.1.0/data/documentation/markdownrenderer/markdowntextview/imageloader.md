<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/imageLoader",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC11imageLoaderAA0a5ImageF0_pSgvp"
  },
  "title" : "imageLoader"
}
-->

# imageLoader

Provides the images, or `nil` to show the alternative text instead.

```
@MainActor var imageLoader: (any MarkdownImageLoader)? { get set }
```

## Discussion

The standard value is a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader), which downloads images through secure connections. Turn images
off for text you do not trust, such as the output of a language model. An image can otherwise send data from the
conversation to a server as part of its URL.