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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownLoadedImage/init(cgImage:scale:)",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11LoadedImageV02cgD05scaleACSo10CGImageRefa_14CoreFoundation7CGFloatVtcfc"
  },
  "title" : "init(cgImage:scale:)"
}
-->

# init(cgImage:scale:)

Creates an image without an animation.

```
init(cgImage: CGImage, scale: CGFloat = 1)
```

## Discussion

To show all frames of a GIF file, let a [`MarkdownRemoteImageLoader`](/documentation/MarkdownRenderer/MarkdownRemoteImageLoader) read it, and return its result unchanged.