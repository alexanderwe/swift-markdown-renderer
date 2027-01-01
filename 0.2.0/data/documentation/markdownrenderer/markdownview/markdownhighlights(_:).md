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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownHighlights(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE18markdownHighlightsyQrSayAD0D9HighlightVGF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownHighlights(_:)"
}
-->

# markdownHighlights(_:)

Shows parts of the text of the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) within this view with a background, such as the matches of a search.

```
nonisolated func markdownHighlights(_ highlights: [MarkdownHighlight]) -> some View
```

## Discussion

If highlights overlap, the later ones are above the earlier ones. They have no effect on watchOS.

Apply this modifier to a single [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), because a range means something different in every document.

```swift
MarkdownView(document)
    .markdownHighlights(matches.map { match in
        MarkdownHighlight(match, appearance: match == currentMatch ? .prominent : .automatic)
    })
```