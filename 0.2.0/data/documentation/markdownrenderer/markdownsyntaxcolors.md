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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownSyntaxColors",
  "metadataVersion" : "0.1.0",
  "role" : "Structure",
  "symbol" : {
    "kind" : "Structure",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A12SyntaxColorsV"
  },
  "title" : "MarkdownSyntaxColors"
}
-->

# MarkdownSyntaxColors

The colors for the parts of the code in a code block.

```
struct MarkdownSyntaxColors
```

## Overview

`nil` stands for the color of the code around it. The default colors fit to a light and to a dark background, and are stronger
with increased contrast.

```swift
var theme = MarkdownTheme()
theme.codeBlock.syntaxColors.keyword = .pink
```

They only have an effect if there is a [`MarkdownSyntaxHighlighter`](/documentation/MarkdownRenderer/MarkdownSyntaxHighlighter), which is the case with the package trait
`SyntaxHighlighting`.