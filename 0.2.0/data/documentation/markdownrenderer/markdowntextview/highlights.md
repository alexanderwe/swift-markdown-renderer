<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/highlights",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC10highlightsSayAA0A9HighlightVGvp"
  },
  "title" : "highlights"
}
-->

# highlights

The parts of the text with a background of their own, such as the matches of a search.

```
@MainActor var highlights: [MarkdownHighlight] { get set }
```

## Discussion

If they overlap, the later ones are above the earlier ones. The highlights stay when the document changes, so that they
remain while text arrives at its end. Remove or replace them together with a different document.