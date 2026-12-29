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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/setBlockView(for:content:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC08setBlockD03for7contentyAA0aF4TypeVyxG_q_AA0a6CustomF0VyxGctSHRz7SwiftUI0D0R_r0_lF"
  },
  "title" : "setBlockView(for:content:)"
}
-->

# setBlockView(for:content:)

Shows certain blocks with a view of its own.

```
@MainActor func setBlockView<Content>(for type: MarkdownBlockType<Content>, @ViewBuilder content: @escaping @MainActor (MarkdownCustomBlock<Content>) -> some View) where Content : Hashable, Content : Sendable
```

## Parameters

`type`

The blocks to replace. A previous view for the same type is not used anymore.

`content`

Creates the view for a block. It is called again whenever the block changes.

## Discussion

Use it for blocks that are more than text, such as diagrams:

```swift
textView.setBlockView(for: .codeBlock(language: "mermaid")) { block in
    DiagramView(source: block.content.code)
}
```

The available width is proposed to the view, and it decides about its height. A view without a height of its own, such
as a chart, needs a `frame(height:)`. Wrap views of UIKit or AppKit in a `UIViewRepresentable` or
`NSViewRepresentable`.

When people select text, the block can only be selected as a whole, and copying it gives the original text.

Only the views near the visible area exist. A view keeps its state while the block is still being received, but loses it
when it was far away for some time.