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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownBlockType",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A9BlockTypeV"
  },
  "title" : "MarkdownBlockType"
}
-->

# MarkdownBlockType

The blocks that an app can show with a view of its own.

```
struct MarkdownBlockType<Content> where Content : Hashable, Content : Sendable
```

## Overview

`Content` is what the view gets, for example a [`MarkdownTable`](/documentation/MarkdownRendererCore/MarkdownTable) for [`table`](/documentation/MarkdownRenderer/MarkdownBlockType/table):

```swift
MarkdownView(text)
    .markdownBlockView(for: .codeBlock(language: "mermaid")) { block in
        DiagramView(source: block.content.code)
    }
    .markdownBlockView(for: .table) { block in
        SortableTable(block.content)
    }
```