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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownItemType",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8ItemTypeV"
  },
  "title" : "MarkdownItemType"
}
-->

# MarkdownItemType

The parts of a text that an app can add a context menu or an action to.

```
struct MarkdownItemType<Content> where Content : Hashable, Content : Sendable
```

## Overview

`Content` is what you get for each of them, for example a [`MarkdownLink`](/documentation/MarkdownRendererCore/MarkdownLink) for [`link`](/documentation/MarkdownRenderer/MarkdownItemType/link). To replace whole
blocks with views of your own, see [`MarkdownBlockType`](/documentation/MarkdownRenderer/MarkdownBlockType).