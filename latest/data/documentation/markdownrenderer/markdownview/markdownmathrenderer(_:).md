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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownMathRenderer(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE012markdownMathE0yQrAD0dgE0_pSgF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownMathRenderer(_:)"
}
-->

# markdownMathRenderer(_:)

Sets the object that draws the formulas for [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view.

```
nonisolated func markdownMathRenderer(_ renderer: (any MarkdownMathRenderer)?) -> some View
```

## Parameters

`renderer`

The renderer, or `nil` to show the LaTeX source instead.

## Discussion

By default, `SwiftMathRenderer` draws them if the package trait `Math` is turned on. On watchOS, formulas always appear
as their source, whatever the renderer is.