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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/scrollRangeToVisible(_:animated:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC20scrollRangeToVisible_8animatedySo8_NSRangeV_SbtF"
  },
  "title" : "scrollRangeToVisible(_:animated:)"
}
-->

# scrollRangeToVisible(_:animated:)

Scrolls the views around this one until a range is visible, and code or a table that is too wide as well.

```
@MainActor func scrollRangeToVisible(_ range: NSRange, animated: Bool = false)
```

## Parameters

`range`

A part of [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text).

`animated`

Whether the text moves smoothly. This is easier to follow if the range is close, for example from one
search result to the next.

## Discussion

Nothing moves if the range is already visible with a little space around it, or if it does not exist. If the view was
not laid out yet, for example because it was only just added to a list, it scrolls as soon as it has a layout.

An animation always takes the same short time, however far away the range is. It stops when the user scrolls, and there
is none with the accessibility setting *Reduce Motion*. Code and tables that are too wide always scroll at once.