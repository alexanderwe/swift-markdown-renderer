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

Downloads images and prepares them for the screen. Views use it if no other loader is set.

```
struct MarkdownRemoteImageLoader
```

## Overview

Images can come from a text nobody has checked, so the loader is careful: it only follows secure connections, also after a
redirect, sends no cookies, stops at a certain number of bytes and refuses images that would need too much memory. Large
images are scaled down while they are decoded, and animated ones show their first frame.

```swift
var loader = MarkdownRemoteImageLoader()
loader.maximumByteCount = 2_000_000

MarkdownView(text)
    .markdownImageLoader(loader)
```

The address of an image can contain information, for example if somebody tricks a language model into writing a part of the
conversation into it. Wrap the loader to accept known servers only:

```swift
struct TrustedImageLoader: MarkdownImageLoader {
    private let loader = MarkdownRemoteImageLoader()

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard url.host() == "images.example.com" else { throw .unsupportedURL }
        return try await loader.image(for: url)
    }
}
```