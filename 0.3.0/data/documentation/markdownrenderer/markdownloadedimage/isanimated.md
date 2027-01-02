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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownLoadedImage/isAnimated",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11LoadedImageV10isAnimatedSbvp"
  },
  "title" : "isAnimated"
}
-->

# isAnimated

Whether the image moves.

```
var isAnimated: Bool { get }
```

## Discussion

This is `false` for a file with several frames if only the first one was loaded, because the image is too large or
[`loadsAnimations`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader/loadsAnimations) is turned off.