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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuShareLink/init(_:systemImage:item:)-1uom3",
  "metadataVersion" : "0.1.0",
  "role" : "Initializer",
  "symbol" : {
    "kind" : "Initializer",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A13MenuShareLinkV_11systemImage4itemAC10Foundation23LocalizedStringResourceVSg_SSSgAA0a6LoadedG0Vtcfc"
  },
  "title" : "init(_:systemImage:item:)"
}
-->

# init(_:systemImage:item:)

Creates a command that shares an image as it is on screen. Without a title, it is called Share.

```
init(_ title: LocalizedStringResource? = nil, systemImage: String? = "square.and.arrow.up", item: MarkdownLoadedImage)
```

## Discussion

Of an animated image, this is the frame that was visible, see [`isAnimated`](/documentation/MarkdownRenderer/MarkdownLoadedImage/isAnimated).