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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownTextSelection(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE21markdownTextSelectionyQrAD0dG13SelectabilityOF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownTextSelection(_:)"
}
-->

# markdownTextSelection(_:)

Controls whether people can select the text of `MarkdownView`s within this view.

```
nonisolated func markdownTextSelection(_ selectability: MarkdownTextSelectability) -> some View
```

## Discussion

The text can be selected by default. `textSelection(_:)` has no effect on a `MarkdownView`. There is no text
selection on tvOS and watchOS.