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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/scrollRangeToVisible(_:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC20scrollRangeToVisibleyySo8_NSRangeVF"
  },
  "title" : "scrollRangeToVisible(_:)"
}
-->

# scrollRangeToVisible(_:)

Scrolls the views around this one until a range is visible, and code or a table that is too wide as well.

```
@MainActor func scrollRangeToVisible(_ range: NSRange)
```

## Parameters

`range`

A part of [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text).

## Discussion

Nothing moves if the range is already visible with a little space around it, or if it does not exist. If the view was
not laid out yet, for example because it was only just added to a list, it scrolls as soon as it has a layout.