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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/selectedRange",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Property",
  "symbol" : {
    "kind" : "Instance Property",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC13selectedRangeSo8_NSRangeVSgvp"
  },
  "title" : "selectedRange"
}
-->

# selectedRange

The selected part of [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), or `nil` if nothing is selected.

```
@MainActor var selectedRange: NSRange? { get set }
```

## Discussion

Setting it selects the text as if the user had done it, but never takes the keyboard away from a text field. It does not
scroll the views around the text. Only code that is wider than the view scrolls until the beginning of the selection is
visible.

A window has one selection, so selecting text in a view removes the selection from all others.