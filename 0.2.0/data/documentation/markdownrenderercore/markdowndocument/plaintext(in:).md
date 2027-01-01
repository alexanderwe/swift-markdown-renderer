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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/plainText(in:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV9plainText2inSSSo8_NSRangeV_tF"
  },
  "title" : "plainText(in:)"
}
-->

# plainText(in:)

Creates the plain text to copy for a selection.

```
func plainText(in range: NSRange) -> String
```

## Parameters

`range`

A range in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units. Parts outside of the text are ignored.

## Discussion

Unlike [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), it also makes sense without the rendering:

- Images are replaced by their alternative text, and formulas by their LaTeX source with delimiters.
- List items and footnotes get their marker, and nested ones are indented. This does not happen if the selection lies
  within a single block of a longer document, because then only its text is of interest.
- The cells of a table are separated by tabs, so that they can be pasted into a spreadsheet. Line breaks within a cell
  become spaces for the same reason.