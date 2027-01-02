<!--
{
  "availability" : [
    "iOS: 26.0.0 -",
    "iPadOS: 26.0.0 -",
    "macCatalyst: 26.0.0 -",
    "macOS: 26.0.0 -",
    "tvOS: 26.0.0 -",
    "visionOS: 26.0.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView",
  "metadataVersion" : "0.1.0",
  "role" : "Class",
  "symbol" : {
    "kind" : "Class",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "c:@M@MarkdownRenderer@objc(cs)MarkdownTextView"
  },
  "title" : "MarkdownTextView"
}
-->

# MarkdownTextView

Shows a Markdown document. Its text can be selected across all paragraphs, code blocks and tables.

```
@MainActor final class MarkdownTextView
```

## Overview

The view is as high as its document and does not scroll by itself. Place it in a scroll view, a collection view cell or
a SwiftUI hierarchy. It finds the scroll views around it, lays out the text close to the visible area first and only draws
that part, so a very long document appears as fast as a short one.

With Auto Layout, the height follows from the width, like for a label. The text of a short document is not stretched, so
a chat bubble that limits its width with `lessThanOrEqualTo` shrinks to fit.