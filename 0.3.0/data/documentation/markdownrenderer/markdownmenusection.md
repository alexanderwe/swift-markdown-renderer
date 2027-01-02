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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuSection",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11MenuSectionV"
  },
  "title" : "MarkdownMenuSection"
}
-->

# MarkdownMenuSection

A group of commands that is separated from the others, in the menu for selected text or for a part of the text.

```
struct MarkdownMenuSection
```

## Overview

It is created in the same way as a `Section`, and is not shown if it is empty:

```swift
.markdownContextMenu(for: .link) { item in
    MarkdownMenuButton("Save for Later") { readingList.add(item.content.destination) }
    MarkdownMenuSection {
        MarkdownMenuButton("Report", role: .destructive) { report(item) }
    }
}
```