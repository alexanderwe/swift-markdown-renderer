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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownView/markdownBlockView(for:content:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE013markdownBlockC03for7contentQrAD0dG4TypeVyqd__G_qd_0_AD0d6CustomG0Vyqd__GYbScMYcctSHRd__s8SendableRd__AaBRd_0_r0_lF::SYNTHESIZED::s:16MarkdownRenderer0A4ViewV"
  },
  "title" : "markdownBlockView(for:content:)"
}
-->

# markdownBlockView(for:content:)

Shows certain blocks of [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view with a view of your own.

```
nonisolated func markdownBlockView<Content>(for type: MarkdownBlockType<Content>, @ViewBuilder content: @escaping @MainActor (MarkdownCustomBlock<Content>) -> some View) -> some View where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The blocks to replace.

`content`

Creates the view for a block. It is called again whenever the block changes.

## Discussion

Use it for blocks that are more than text, such as diagrams:

```swift
MarkdownView(message.text, isComplete: message.isComplete)
    .markdownBlockView(for: .codeBlock(language: "mermaid")) { block in
        if block.isComplete {
            DiagramView(source: block.content.code)
        } else {
            ProgressView()
        }
    }
```

Your view gets the available width and decides its own height. If it has no height of its own, like a chart, add a
`frame(height:)`. It inherits the environment of the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView), except for your custom block views, and handles
touches, keyboard focus and accessibility itself. Users can only select the block as a whole, and copying it gives them
the original text.

Only views near the visible area exist. Your view keeps its state while its block is still streaming, but loses it after
being far away for some time.

Apply the modifier several times for different blocks. The innermost one wins if there are several for the same type.