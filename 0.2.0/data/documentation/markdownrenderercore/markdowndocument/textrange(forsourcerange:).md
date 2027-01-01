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
  "identifier" : "/documentation/MarkdownRendererCore/MarkdownDocument/textRange(forSourceRange:)",
  "metadataVersion" : "0.1.0",
  "role" : "Instance Method",
  "symbol" : {
    "kind" : "Instance Method",
    "modules" : [
      "MarkdownRendererCore"
    ],
    "preciseIdentifier" : "s:20MarkdownRendererCore0A8DocumentV9textRange09forSourceF0So8_NSRangeVSnySiG_tF"
  },
  "title" : "textRange(forSourceRange:)"
}
-->

# textRange(forSourceRange:)

Finds the rendered text for a part of the source.

```
func textRange(forSourceRange range: Range<Int>) -> NSRange
```

## Parameters

`range`

UTF-8 offsets in [`source`](/documentation/MarkdownRendererCore/MarkdownDocument/source).

## Return Value

A range in [`text`](/documentation/MarkdownRendererCore/MarkdownDocument/text), in UTF-16 code units.

## Discussion

The result is as exact as described for [`sourceRange(forTextRange:)`](/documentation/MarkdownRendererCore/MarkdownDocument/sourceRange(forTextRange:)) and has a length of 0 if the range only contains
syntax. Footnotes are rendered at the end of the document. A range that contains a footnote as well as other text
therefore also covers everything in between.

The source is parsed again for this, so call it on demand and not for every frame.