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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/html(in:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV4html2inSSSo8_NSRangeV_tF"
  },
  "title" : "html(in:)"
}
-->

# html(in:)

Creates the formatted text to copy for a selection, as a fragment of HTML.

```
func html(in range: NSRange) -> String
```

## Parameters

`range`

A range in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units. Parts outside of the text are ignored.

## Discussion

Put it on the pasteboard together with [`plainText(in:)`](/documentation/MarkdownRendererCore/MarkdownDocument/plainText(in:)), so that headings, lists and tables survive in apps for
formatted
text. It contains no colors and fonts, because the text should look like the one around it.

Documents can come from untrusted sources, and nobody sees what is copied. Images are therefore replaced by their
alternative text, because the other app would load them, and only links to websites, mail addresses and phone numbers are
kept.