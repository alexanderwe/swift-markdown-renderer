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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType/image(type:)",
  "metadataVersion" : "0.1.0",
  "role" : "Type Method",
  "symbol" : {
    "kind" : "Type Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeVAA0aB4Core0A5ImageVRszrlE5image4typeACyAFGAA0afD0O_tFZ"
  },
  "title" : "image(type:)"
}
-->

# image(type:)

The images of one type only.

```
static func image(type: MarkdownImageType) -> MarkdownItemType<Content>
```

## Discussion

Use `.image(type: .standalone)` if your menu or action would be out of place for the small images in a sentence, such as
icons. Those then behave like the text around them.