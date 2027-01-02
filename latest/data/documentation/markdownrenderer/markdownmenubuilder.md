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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuBuilder",
  "metadataVersion" : "0.1.0",
  "role" : "Enumeration",
  "symbol" : {
    "kind" : "Enumeration",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A11MenuBuilderO"
  },
  "title" : "MarkdownMenuBuilder"
}
-->

# MarkdownMenuBuilder

Collects the items of a menu for selected text or for a part of the text.

```
@resultBuilder enum MarkdownMenuBuilder
```

## Overview

It supports conditions, loops and checks for availability. Use a [`MarkdownMenuButton`](/documentation/MarkdownRenderer/MarkdownMenuButton), a [`MarkdownMenuToggle`](/documentation/MarkdownRenderer/MarkdownMenuToggle), a
[`MarkdownMenu`](/documentation/MarkdownRenderer/MarkdownMenu), a [`MarkdownMenuSection`](/documentation/MarkdownRenderer/MarkdownMenuSection), a [`MarkdownMenuShareLink`](/documentation/MarkdownRenderer/MarkdownMenuShareLink) and [`MarkdownLinkCommands`](/documentation/MarkdownRenderer/MarkdownLinkCommands). Other views cannot be a
part of these menus.