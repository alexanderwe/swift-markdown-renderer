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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownHighlight",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A9HighlightV"
  },
  "title" : "MarkdownHighlight"
}
-->

# MarkdownHighlight

A part of the text with a background, such as the match of a search or a quote.

```
struct MarkdownHighlight
```

## Overview

Highlights do not change the layout, and the text stays selectable. If you do not choose an appearance, they look like the
matches of a search:

```swift
MarkdownView(document)
    .markdownHighlights(matches.map { MarkdownHighlight($0) })
```

Assistive technologies do not announce highlights. Offer another way to get to them, for example a button for the next match
that uses [`markdownScrollTarget(_:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownScrollTarget(_:)).

Blocks that are replaced by a view of your app do not show highlights.