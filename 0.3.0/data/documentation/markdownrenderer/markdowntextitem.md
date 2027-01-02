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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextItem",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextItemV"
  },
  "title" : "MarkdownTextItem"
}
-->

# MarkdownTextItem

A part of the text that the user interacts with, such as a link or an image.

```
struct MarkdownTextItem<Content> where Content : Hashable, Content : Sendable
```

## Overview

In the modifiers for SwiftUI, the [`MarkdownItemType`](/documentation/MarkdownRenderer/MarkdownItemType) determines the `Content`, for example a
[`MarkdownLink`](/documentation/MarkdownRendererCore/MarkdownLink). The delegate of a text view gets an [`AnyMarkdownTextItem`](/documentation/MarkdownRenderer/AnyMarkdownTextItem).

To get the items of a text without any interaction, for example for an Xcode preview or a test, use
[`items(of:)`](/documentation/MarkdownRendererCore/MarkdownDocument/items(of:)).