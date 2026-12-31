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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTheme/Image-swift.struct/showsPlaybackButton",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A5ThemeV5ImageV19showsPlaybackButtonSbvp"
  },
  "title" : "showsPlaybackButton"
}
-->

# showsPlaybackButton

Whether people can pause and play an animated image with a button in its corner.

```
var showsPlaybackButton: Bool
```

## Discussion

The button appears on images that stand on their own and are large enough for it. If the image is also a link, the
rest of it still opens the link. On a Mac, the button shows up when the pointer is over the image, and stays while
the image is paused. On tvOS and watchOS, images have no button.