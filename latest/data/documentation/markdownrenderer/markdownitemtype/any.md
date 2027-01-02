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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType/any",
  "metadataVersion" : "0.1.0",
  "role" : "Type Property",
  "symbol" : {
    "kind" : "Type Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeVA2A0aC7ContentORszrlE3anyACyAEGvpZ"
  },
  "title" : "any"
}
-->

# any

Everything that the other types stand for, except for what you handle separately.

```
static var any: `Self` { get }
```

## Discussion

This is useful for a command that makes sense for all items, such as one that reports them. Later versions can add other
items, which are then included as well.