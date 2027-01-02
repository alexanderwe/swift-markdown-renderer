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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType/image",
  "metadataVersion" : "0.1.0",
  "role" : "Type Property",
  "symbol" : {
    "kind" : "Type Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeVAA0aB4Core0A5ImageVRszrlE5imageACyAFGvpZ"
  },
  "title" : "image"
}
-->

# image

All images, including those within a line of text or a link, except for the types you handle separately.

```
static var image: `Self` { get }
```

## Discussion

An image that you show with a view of your own is not included, see [`image`](/documentation/MarkdownRenderer/MarkdownBlockType/image). Add a
`contextMenu(menuItems:)` or a gesture to that view instead.