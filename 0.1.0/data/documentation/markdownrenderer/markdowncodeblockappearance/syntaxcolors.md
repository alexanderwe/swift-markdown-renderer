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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownCodeBlockAppearance/syntaxColors",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A19CodeBlockAppearanceV12syntaxColorsAA0a6SyntaxG0VSgvp"
  },
  "title" : "syntaxColors"
}
-->

# syntaxColors

The colors of keywords, strings and so on.

```
var syntaxColors: MarkdownSyntaxColors?
```

## Discussion

`nil` stands for those of the theme. If the style has a [`textColor`](/documentation/MarkdownRenderer/MarkdownCodeBlockAppearance/textColor) of its own, the whole code has this one, because the
theme does not know the background.