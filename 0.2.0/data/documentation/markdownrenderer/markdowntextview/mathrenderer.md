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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/mathRenderer",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC04mathB0AA0a4MathB0_pSgvp"
  },
  "title" : "mathRenderer"
}
-->

# mathRenderer

Draws the formulas, or `nil` to show the LaTeX source instead.

```
@MainActor var mathRenderer: (any MarkdownMathRenderer)? { get set }
```

## Discussion

By default, this is a `SwiftMathRenderer` if the package trait `Math` is turned on, and `nil` otherwise.