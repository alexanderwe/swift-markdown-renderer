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

Shows certain blocks with a view of your own.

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

Your view gets the available width and decides its own height. If it has no height of its own, like a chart, add a
`frame(height:)`. To use a view of UIKit or AppKit, wrap it in a `UIViewRepresentable` or `NSViewRepresentable`.

Users can only select the block as a whole, and copying it gives them the original text.

Only views near the visible area exist. Your view keeps its state while its block is still streaming, but loses it after
being far away for some time.