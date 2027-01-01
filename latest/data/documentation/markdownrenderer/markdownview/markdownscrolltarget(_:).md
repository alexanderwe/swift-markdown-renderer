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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownScrollTarget(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE20markdownScrollTargetyQrAA7BindingVySo8_NSRangeVSgGF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownScrollTarget(_:)"
}
-->

# markdownScrollTarget(_:)

Scrolls the views around the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) within this view until a range is visible.

```
nonisolated func markdownScrollTarget(_ range: Binding<NSRange?>) -> some View
```

## Discussion

Set the binding to a range of [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text) to scroll. It becomes `nil` as soon as the
range is visible, so the text does not jump back when the user scrolls away and the view is created again. If the text
does not exist yet, the view scrolls when it arrives. The modifier has no effect on watchOS.

Set the binding within `withAnimation(_:_:)` to move the text smoothly. The animation always has the same short duration,
whichever one you pass, and stops when the user scrolls. There is none with the accessibility setting *Reduce Motion*:

```swift
Button("Next Match") {
    withAnimation { scrollTarget = nextMatch }
}
```

A row of a lazy stack or a list only exists near the visible area. Scroll to the row with the proxy of a
`ScrollViewReader` until it exists, and set the binding afterwards. <doc://dev.alexanderweiss.swift_markdown_renderer/documentation/SwiftMarkdownRenderer/HighlightingText> shows how.

> Important: Do not use an anchor or a `ScrollPosition` for this. On iOS, SwiftUI then keeps returning to the edge of the
> row instead of staying at the text.

Apply this modifier to a single [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), because a range means something different in every document.