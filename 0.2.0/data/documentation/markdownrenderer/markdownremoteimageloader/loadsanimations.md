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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A17RemoteImageLoaderV15loadsAnimationsSbvp"
  },
  "title" : "loadsAnimations"
}
-->

# loadsAnimations

Whether animated images play. GIF, PNG, WebP, HEIC and AVIF files can contain several frames.

```
var loadsAnimations: Bool
```

## Discussion

Images that are larger than [`maximumPixelLength`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/maximumPixelLength) always show their first frame. Playing them needs a lot of energy.