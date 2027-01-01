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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownImageLoader",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11ImageLoaderP"
  },
  "title" : "MarkdownImageLoader"
}
-->

# MarkdownImageLoader

Provides the images of a document.

```
protocol MarkdownImageLoader : Hashable, Sendable
```

## Overview

Without a loader, views show the alternative text of an image. [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) loads images from the internet
and from the text itself. Create your own loader for images that are part of the app or come from a service that needs more
than a URL.

Only a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) can create animated images. If your loader finds GIF files somewhere else, let it pass
them on to that one, and return the result unchanged:

```swift
struct AppImageLoader: MarkdownImageLoader {
    private let loader = {
        var loader = MarkdownRemoteImageLoader()
        loader.allowedSchemes = ["file"]
        return loader
    }()

    func image(for url: URL) async throws(MarkdownImageError) -> MarkdownLoadedImage {
        guard url.scheme == "app",
              let file = Bundle.main.url(forResource: url.lastPathComponent, withExtension: nil)
        else { throw .unsupportedURL }
        return try await loader.image(for: file)
    }
}
```

If you only have the data of a file, pass it on as a `data` URL.

Images are kept and shared by all views whose loaders are equal. Structures get the `Hashable` conformance for free if all
their properties are hashable. Classes and actors are compared by their identity.