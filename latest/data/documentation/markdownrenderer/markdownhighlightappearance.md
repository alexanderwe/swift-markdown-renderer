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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownHighlightAppearance",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A19HighlightAppearanceV"
  },
  "title" : "MarkdownHighlightAppearance"
}
-->

# MarkdownHighlightAppearance

How a [`MarkdownHighlight`](/documentation/MarkdownRenderer/MarkdownHighlight) looks.

```
struct MarkdownHighlightAppearance
```

## Overview

Every line of the text gets its own shape. You can use any SwiftUI `Shape`, even in UIKit and AppKit:

```swift
MarkdownHighlightAppearance(background: .green.opacity(0.3), shape: .capsule)
```