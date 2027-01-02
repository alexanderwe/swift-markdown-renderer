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

Provides the images. By default, this is `nil`, and you see the alternative text of an image instead.

```
@MainActor var imageLoader: (any MarkdownImageLoader)? { get set }
```

## Discussion

Set a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) to load images through secure connections, or its variant for embedded images to only
show those that are a part of the text:

```swift
textView.imageLoader = MarkdownRemoteImageLoader()
textView.imageLoader = MarkdownRemoteImageLoader.embedded
```

> Important: An image from the internet is loaded as soon as it is visible, and nobody has to click on anything. Its URL
> can contain data, such as a part of a conversation that a language model was tricked into writing there. Only show
> embedded images in text you do not trust, or write a loader that only accepts certain servers.