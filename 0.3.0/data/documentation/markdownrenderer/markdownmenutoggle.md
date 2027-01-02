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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMenuToggle",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A10MenuToggleV"
  },
  "title" : "MarkdownMenuToggle"
}
-->

# MarkdownMenuToggle

A command that turns something on and off, in the menu for selected text or for a part of the text, such as a link.

```
struct MarkdownMenuToggle
```

## Overview

It is created in the same way as a `Toggle`, and has a checkmark while it is on:

```swift
MarkdownMenuToggle("Bookmark", systemImage: "bookmark", isOn: $model.isBookmarked)
```