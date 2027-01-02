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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuButton",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A10MenuButtonV"
  },
  "title" : "MarkdownMenuButton"
}
-->

# MarkdownMenuButton

A command in the menu for selected text or in the context menu of a part of the text, such as a link.

```
struct MarkdownMenuButton
```

## Overview

Create it in the closure of [`markdownEditMenu(menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownEditMenu(menu:)) or
[`markdownContextMenu(for:menu:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownContextMenu(for:menu:)-5vemy).

It is created in the same way as a `Button`. The role has no effect on macOS.