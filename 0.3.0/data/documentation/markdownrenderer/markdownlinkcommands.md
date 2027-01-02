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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownLinkCommands",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12LinkCommandsV"
  },
  "title" : "MarkdownLinkCommands"
}
-->

# MarkdownLinkCommands

The usual commands for a link, which open, copy and share it.

```
struct MarkdownLinkCommands
```

## Overview

A menu contains exactly what you write, so add them if you want to keep them next to your own commands:

```swift
.markdownContextMenu(for: .link) { item in
    MarkdownMenuButton("Save for Later", systemImage: "bookmark") { readingList.add(item.content.destination) }
    MarkdownLinkCommands(for: item.content)
}
```

The titles are translated. The command that opens the link asks for the permission of
[`markdownAllowsOpeningLinks(where:)`](/documentation/MarkdownRenderer/SwiftUICore/View/markdownAllowsOpeningLinks(where:)), and is missing if the app does not allow any links. On an Apple TV,
it is the only one. There are no commands for a link without a valid address.