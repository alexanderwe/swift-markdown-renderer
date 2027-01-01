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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/sourceRange(forTextRange:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV11sourceRange07forTextF0SnySiGSo8_NSRangeV_tF"
  },
  "title" : "sourceRange(forTextRange:)"
}
-->

# sourceRange(forTextRange:)

Finds the source of a part of the rendered text, for example to quote the Markdown of a selection.

```
func sourceRange(forTextRange range: NSRange) -> Range<Int>
```

## Parameters

`range`

A range in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units.

## Return Value

UTF-8 offsets in [`source`](/documentation/MarkdownRendererCore/MarkdownDocument/source).

## Discussion

Within plain text and code, the result is exact to the character. Elements that are not rendered as they are written, such
as images, formulas and escaped characters, are only included as a whole. If the position of a text cannot be determined,
the result covers its paragraph or table cell. If the document was created before all text was received, it can cover the
whole block. Syntax at the edges, such as the asterisks around a selected bold word, is not included.

The source is parsed again for this, so call it on demand and not for every frame.