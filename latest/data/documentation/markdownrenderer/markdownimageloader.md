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

[`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) is the standard loader. Create your own one for images that are part of the app or come from a
service that needs more than a URL.

Images are kept and shared by all views whose loaders are equal. Structures get the `Hashable` conformance for free if all
their properties are hashable, classes and actors are compared by their identity.