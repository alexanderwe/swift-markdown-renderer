<!--
{
  "availability" : [
    "iOS: 26.0 -",
    "iPadOS: 26.0 -",
    "macCatalyst: 26.0 -",
    "macOS: 26.0 -",
    "tvOS: 26.0 -",
    "visionOS: 26.0 -",
    "watchOS: 26.0 -"
  ],
  "documentType" : "symbol",
  "framework" : "SwiftMarkdownRenderer",
  "identifier" : "/documentation/MarkdownRenderer/SwiftUICore/View/markdownBlockView(for:content:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer",
      "SwiftUICore"
    ],
    "preciseIdentifier" : "s:7SwiftUI4ViewP16MarkdownRendererE013markdownBlockC03for7contentQrAD0dG4TypeVyqd__G_qd_0_AD0d6CustomG0Vyqd__GYbScMYcctSHRd__s8SendableRd__AaBRd_0_r0_lF"
  },
  "title" : "markdownBlockView(for:content:)"
}
-->

# markdownBlockView(for:content:)

Shows certain blocks of [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView)s within this view with a view of its own.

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

The available width is proposed to the view, and it decides about its height. A view without a height of its own, such
as a chart, needs a `frame(height:)`. It inherits the environment of the [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) and handles touches, the
keyboard focus and accessibility itself. Another [`MarkdownView`](/documentation/MarkdownRenderer/MarkdownView) inside of it shows all blocks as usual. When people
select text, the block can only be selected as a whole, and copying it gives the original text.

Only the views near the visible area exist. A view keeps its state while the block is still being received, but loses it
when it was far away for some time.

Apply the modifier several times for different blocks. The innermost one wins if there are several for the same type.