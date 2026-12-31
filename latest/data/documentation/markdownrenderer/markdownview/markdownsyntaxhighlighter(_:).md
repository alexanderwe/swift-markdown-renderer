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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownSyntaxHighlighter(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE25markdownSyntaxHighlighteryQrAD0dgH0_pSgF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownSyntaxHighlighter(_:)"
}
-->

# markdownSyntaxHighlighter(_:)

Sets the object that finds the keywords, strings and so on in the code blocks of [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownSyntaxHighlighter(_ highlighter: (any MarkdownSyntaxHighlighter)?) -> some View
```

## Parameters

`highlighter`

The highlighter, or `nil` to show all code in one color.

## Discussion

By default, `TreeSitterHighlighter` does this if the package trait `SyntaxHighlighting` is turned on. The colors are a
part of the theme, see [`MarkdownSyntaxColors`](/documentation/MarkdownRenderer/MarkdownSyntaxColors).