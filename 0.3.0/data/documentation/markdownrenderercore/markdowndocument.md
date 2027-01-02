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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV"
  },
  "title" : "MarkdownDocument"
}
-->

# MarkdownDocument

A parsed Markdown document.

```
struct MarkdownDocument
```

## Overview

A document is an immutable value that can be created on any thread and shared freely.
Parsing large sources off the main actor keeps scrolling smooth:

```swift
let document = await MarkdownDocument.parse(source)
```