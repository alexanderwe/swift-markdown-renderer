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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextItem/loadedImage",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextItemV11loadedImageAA0a6LoadedF0VSgvp"
  },
  "title" : "loadedImage"
}
-->

# loadedImage

The image as it is on screen, or `nil` if there is none. Links never have one.

```
var loadedImage: MarkdownLoadedImage? { get }
```

## Discussion

This saves you from loading the image again, for example to copy it. Large images are scaled down, and of an animated one,
you get the frame that was visible, see [`isAnimated`](/documentation/MarkdownRenderer/MarkdownLoadedImage/isAnimated). Load the address in
[`source`](/documentation/MarkdownRendererCore/MarkdownImage/source) if you need the original file.

The image is missing while it is loading, if it could not be loaded, and if the view has no loader. It can also be missing
after the system was low on memory. Your own loader can then load it again.