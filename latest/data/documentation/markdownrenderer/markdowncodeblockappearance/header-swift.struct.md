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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownCodeBlockAppearance/Header-swift.struct",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A19CodeBlockAppearanceV6HeaderV"
  },
  "title" : "MarkdownCodeBlockAppearance.Header"
}
-->

# MarkdownCodeBlockAppearance.Header

The line above the code with the name of the language and a button that copies the code.

```
struct Header
```

## Overview

The header is not a part of the text, so it can neither be selected nor copied. A code block has none if there is nothing
to show in it. There is no button on tvOS and watchOS.