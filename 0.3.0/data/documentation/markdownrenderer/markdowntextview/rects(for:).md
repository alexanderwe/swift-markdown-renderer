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
  "identifier" : "/documentation/MarkdownRenderer/MarkdownTextView/rects(for:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRenderer"
    ],
    "preciseIdentifier" : "s:16MarkdownRenderer0A8TextViewC5rects3forSaySo6CGRectVGSo8_NSRangeV_tF"
  },
  "title" : "rects(for:)"
}
-->

# rects(for:)

Returns the areas that a part of the text covers, one for each line, in the coordinates of this view.

```
@MainActor func rects(for range: NSRange) -> [CGRect]
```

## Parameters

`range`

A range in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units.

## Return Value

The areas that are visible. Text that is not laid out yet has none, and the same goes for the part of a wide
table that somebody would have to scroll to.

## Discussion

Use it to show something next to the text, such as a popover. The areas change when the layout does, for example because
the view gets another width, or because more text arrives.