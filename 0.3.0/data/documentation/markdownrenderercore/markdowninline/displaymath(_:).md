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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownInline/displayMath(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Case",
  "symbol" : {
    "kind" : "Case",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A6InlineO11displayMathyACSScACmF"
  },
  "title" : "MarkdownInline.displayMath(_:)"
}
-->

# MarkdownInline.displayMath(_:)

A formula written with the delimiters `$$…$$` or `\[…\]`. The associated value is the LaTeX source.

```
case displayMath(String)
```

## Discussion

It is shown separately from the text if it stands on its own line, and like [`MarkdownInline.math(_:)`](/documentation/MarkdownRendererCore/MarkdownInline/math(_:)) otherwise.