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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuContent",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11MenuContentV"
  },
  "title" : "MarkdownMenuContent"
}
-->

# MarkdownMenuContent

The items that a [`MarkdownMenuBuilder`](/documentation/MarkdownRenderer/MarkdownMenuBuilder) has collected.

```
struct MarkdownMenuContent
```

## Overview

Use it as the result of your own functions and properties:

```swift
@MarkdownMenuBuilder
private func highlightItems(for selection: MarkdownTextSelection) -> MarkdownMenuContent {
    MarkdownMenuButton("Highlight", systemImage: "highlighter") { highlight(selection.range) }
}
```