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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownMathRenderer",
  "metadataVersion" : "0.1.0",
  "role" : "Protocol",
  "symbol" : {
    "kind" : "Protocol",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0a4MathB0P"
  },
  "title" : "MarkdownMathRenderer"
}
-->

# MarkdownMathRenderer

Turns LaTeX formulas into images.

```
protocol MarkdownMathRenderer : Hashable, Sendable
```

## Overview

The renderer is called on a background thread. If it throws, the LaTeX source is shown instead.

Images are kept and shared by all views whose renderers are equal. Structures get the `Hashable` conformance for free if
all their properties are hashable, classes and actors are compared by their identity.