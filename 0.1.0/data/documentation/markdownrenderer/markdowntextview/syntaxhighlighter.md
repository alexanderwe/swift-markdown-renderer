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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/syntaxHighlighter",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC17syntaxHighlighterAA0a6SyntaxF0_pSgvp"
  },
  "title" : "syntaxHighlighter"
}
-->

# syntaxHighlighter

Finds the keywords, strings and so on in code blocks, or `nil` to show all code in one color.

```
@MainActor var syntaxHighlighter: (any MarkdownSyntaxHighlighter)? { get set }
```

## Discussion

By default, this is a `TreeSitterHighlighter` if the package trait `SyntaxHighlighting` is turned on, and `nil` otherwise.
The colors are a part of the [`theme`](/documentation/MarkdownRenderer/MarkdownTextView/theme), see [`MarkdownSyntaxColors`](/documentation/MarkdownRenderer/MarkdownSyntaxColors).