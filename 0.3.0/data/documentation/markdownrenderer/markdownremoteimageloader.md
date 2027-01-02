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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownRemoteImageLoader",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17RemoteImageLoaderV"
  },
  "title" : "MarkdownRemoteImageLoader"
}
-->

# MarkdownRemoteImageLoader

Downloads images and prepares them for the screen.

```
struct MarkdownRemoteImageLoader
```

## Overview

Views show no images until you choose a loader. In SwiftUI, there are two shorthands for this one:

```swift
MarkdownView(text).markdownImageLoader(.embedded)  // Only images that are a part of the text
MarkdownView(text).markdownImageLoader(.remote)    // Images from the internet as well
```

The loader is careful, because you may not have checked where the text comes from: it only uses secure connections, even
after a redirect, sends no cookies, stops at a certain number of bytes and refuses images that would need too much memory.
Large images are scaled down while they are decoded.

Animated images such as GIF files play while they are visible, unless the user has turned that off in the accessibility
settings of the system. Set [`loadsAnimations`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations) to `false` to only show their first frame.

```swift
var loader = MarkdownRemoteImageLoader()
loader.maximumByteCount = 2_000_000

MarkdownView(text)
    .markdownImageLoader(loader)
```

The URL of an image can still leak data, for example if a language model is tricked into writing a part of the conversation
into it. Wrap the loader to only accept servers you trust:

```swift
struct TrustedImageLoader: MarkdownImageLoader {
    private let loader = MarkdownRemoteImageLoader()

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard url.host() == "images.example.com" else { throw .unsupportedURL }
        return try await loader.image(for: url)
    }
}
```