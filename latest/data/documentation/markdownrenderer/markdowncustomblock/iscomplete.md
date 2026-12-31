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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownCustomBlock/isComplete",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11CustomBlockV10isCompleteSbvp"
  },
  "title" : "isComplete"
}
-->

# isComplete

Whether the whole block has been received. While it is `false`, the content can still grow, and code can break off in the
middle of a line.

```
let isComplete: Bool
```

## Discussion

This is only known if the document comes from a source with `isComplete: false`, from a [`MarkdownStream`](/documentation/MarkdownRenderer/MarkdownStream), or from
[`provisionalDocument`](/documentation/MarkdownRendererCore/MarkdownIncrementalParser/provisionalDocument). All other documents are complete.