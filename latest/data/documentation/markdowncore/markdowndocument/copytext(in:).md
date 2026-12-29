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
  "identifier" : "/documentation/MarkdownCore/MarkdownDocument/copyText(in:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownCore"
    ],
    "preciseIdentifier" : "s:12MarkdownCore0A8DocumentV8copyText2inSSSo8_NSRangeV_tF"
  },
  "title" : "copyText(in:)"
}
-->

# copyText(in:)

Creates the plain text to copy for a selection.

```
func copyText(in range: NSRange) -> String
```

## Parameters

`range`

A range in [`text`](/documentation/MarkdownCore/MarkdownDocument/text), in UTF-16 code units. Parts outside of the text are ignored.

## Discussion

Other than [`text`](/documentation/MarkdownCore/MarkdownDocument/text), it can be read without the rendering:

- Images are replaced by their alternative text, and formulas by their LaTeX source with delimiters.
- List items and footnotes get their marker, and nested ones are indented. This does not happen if the selection lies
  within a single item, because then only its text is of interest.
- The cells of a table are separated by tabs, so that they can be pasted into a spreadsheet.