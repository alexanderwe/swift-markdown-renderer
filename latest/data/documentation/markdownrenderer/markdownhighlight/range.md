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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownHighlight/range",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A9HighlightV5rangeSo8_NSRangeVvp"
  },
  "title" : "range"
}
-->

# range

The highlighted part of [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units.

```
var range: NSRange
```

## Discussion

Only the part that exists is highlighted, so a range can also point to text that has not arrived yet.